import AVFoundation
import Combine
import Foundation
import MediaPlayer
import UIKit

/// Isolated high-frequency progress publisher so scrubbing & synced lyrics update smoothly
/// without re-rendering Home, Library, Search, or NowPlayingSheet's backdrop.
@MainActor
final class PlaybackProgressStore: ObservableObject {
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
}

/// Low-frequency publisher (changes only every ~3-5s on line transitions) so the
/// SyncedLyricsPanel never re-renders all rows on 20fps currentTime ticks.
@MainActor
final class PlaybackActiveLineStore: ObservableObject {
    @Published var activeLyricIndex: Int?
    @Published var lyricsOffset: TimeInterval = 0
}

@MainActor
final class AudioPlayerManager: ObservableObject {
    @Published private(set) var currentTrack: Track?
    @Published private(set) var currentArtworkCandidates: [URL] = []
    @Published private(set) var queue: [Track] = []
    @Published private(set) var currentIndex: Int = -1
    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var isBuffering: Bool = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var shuffleEnabled: Bool = false
    @Published private(set) var repeatMode: RepeatMode = .off
    @Published private(set) var autoplayEnabled: Bool = true

    @Published private(set) var playbackRate: Float = 1.0
    @Published private(set) var sleepTimerOption: SleepTimerOption = .off
    @Published private(set) var sleepTimerRemaining: TimeInterval?

    @Published private(set) var lyrics: LyricsResult?
    @Published private(set) var isLoadingLyrics: Bool = false

    @Published var isShowingNowPlaying: Bool = false

    let progress = PlaybackProgressStore()
    let lyricState = PlaybackActiveLineStore()
    let beatPulse = BeatPulseStore()

    static let supportedRates: [Float] = [0.75, 1.0, 1.25, 1.5]

    private let library: LibraryStore
    private let player = AVQueuePlayer()
    nonisolated(unsafe) private var timeObserverToken: Any?
    nonisolated(unsafe) private var notificationObservers: [NSObjectProtocol] = []

    private var itemStatusCancellable: AnyCancellable?
    private var rateCancellable: AnyCancellable?
    private var loadTask: Task<Void, Never>?
    private var lyricsTask: Task<Void, Never>?
    private var relatedTask: Task<Void, Never>?
    private var artworkTask: Task<Void, Never>?
    private var sleepTimerTask: Task<Void, Never>?

    private var originalQueue: [Track] = []
    private var hasRetriedExpiredStream: Bool = false
    private var isScrubbing: Bool = false
    private var isAudioSessionConfigured: Bool = false
    private var expectedTrackDuration: TimeInterval = 0
    private var hasHandledEndForCurrentItem: Bool = false
    private var cachedArtworkImage: UIImage?

    init(library: LibraryStore) {
        self.library = library
        configureRemoteCommands()
        observePlayer()
    }

    deinit {
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
        }
        for observer in notificationObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Playback Controls

    func play(track: Track, inQueue tracks: [Track]? = nil) {
        if let tracks, !tracks.isEmpty {
            originalQueue = tracks
            if shuffleEnabled {
                var rest = tracks.filter { $0.id != track.id }
                rest.shuffle()
                queue = [track] + rest
                currentIndex = 0
            } else {
                queue = tracks
                currentIndex = tracks.firstIndex(where: { $0.id == track.id }) ?? 0
            }
        } else {
            originalQueue = [track]
            queue = [track]
            currentIndex = 0
            if autoplayEnabled {
                fetchAutoRelated(for: track)
            }
        }
        Haptics.light()
        startPlayback(at: currentIndex, resumeTime: 0, forceRefresh: false)
    }

    func playQueueIndex(_ index: Int) {
        guard queue.indices.contains(index) else { return }
        Haptics.light()
        currentIndex = index
        startPlayback(at: index, resumeTime: 0, forceRefresh: false)
    }

    func togglePlayPause() {
        Haptics.medium()
        if isPlaying {
            pause()
        } else {
            resume()
        }
    }

    func pause() {
        player.pause()
        isPlaying = false
        beatPulse.beatIntensity = 0
        updateNowPlayingPlaybackState()
    }

    func resume() {
        guard currentTrack != nil else { return }
        activateAudioSessionIfNeeded()
        player.volume = 1.0
        if player.currentItem == nil, queue.indices.contains(currentIndex) {
            startPlayback(at: currentIndex, resumeTime: progress.currentTime, forceRefresh: false)
            return
        }
        player.playImmediately(atRate: playbackRate)
        isPlaying = true
        updateNowPlayingPlaybackState()
    }

    func nextTrack() {
        guard !queue.isEmpty else { return }
        Haptics.light()
        if repeatMode == .one {
            seek(to: 0)
            resume()
            return
        }
        let nextIdx = currentIndex + 1
        if queue.indices.contains(nextIdx) {
            currentIndex = nextIdx
            startPlayback(at: nextIdx, resumeTime: 0, forceRefresh: false)
            if autoplayEnabled && nextIdx >= queue.count - 2, let last = queue.last {
                fetchAutoRelated(for: last)
            }
        } else if repeatMode == .all {
            currentIndex = 0
            startPlayback(at: 0, resumeTime: 0, forceRefresh: false)
        } else {
            pause()
            seek(to: 0)
        }
    }

    func previousTrack() {
        guard !queue.isEmpty else { return }
        Haptics.light()
        if progress.currentTime > 3.5 {
            seek(to: 0)
            return
        }
        let prevIdx = currentIndex - 1
        if queue.indices.contains(prevIdx) {
            currentIndex = prevIdx
            startPlayback(at: prevIdx, resumeTime: 0, forceRefresh: false)
        } else if repeatMode == .all {
            currentIndex = queue.count - 1
            startPlayback(at: currentIndex, resumeTime: 0, forceRefresh: false)
        } else {
            seek(to: 0)
        }
    }

    func setPlaybackRate(_ rate: Float) {
        playbackRate = rate
        Haptics.selection()
        if isPlaying {
            player.rate = rate
        }
        updateNowPlayingPlaybackState()
    }

    func toggleAutoplay() {
        Haptics.selection()
        autoplayEnabled.toggle()
        if autoplayEnabled, let current = currentTrack, queue.count <= currentIndex + 2 {
            fetchAutoRelated(for: current)
        }
    }

    // MARK: - Sleep Timer with 5s Smooth Fade-Out

    func setSleepTimer(_ option: SleepTimerOption) {
        sleepTimerTask?.cancel()
        sleepTimerOption = option
        player.volume = 1.0
        Haptics.selection()

        switch option {
        case .off, .endOfTrack:
            sleepTimerRemaining = nil
        case .minutes(let mins):
            let totalSeconds = TimeInterval(mins * 60)
            sleepTimerRemaining = totalSeconds
            let endDate = Date().addingTimeInterval(totalSeconds)
            sleepTimerTask = Task { [weak self] in
                while !Task.isCancelled {
                    guard let self else { return }
                    let remaining = endDate.timeIntervalSinceNow
                    if remaining <= 0 {
                        self.player.volume = 0.0
                        self.pause()
                        self.player.volume = 1.0
                        self.sleepTimerOption = .off
                        self.sleepTimerRemaining = nil
                        return
                    }
                    self.sleepTimerRemaining = remaining
                    if remaining <= 5.0 {
                        let factor = max(0.0, min(1.0, Float(remaining / 5.0)))
                        self.player.volume = factor
                        try? await Task.sleep(nanoseconds: 100_000_000)
                    } else {
                        try? await Task.sleep(nanoseconds: 500_000_000)
                    }
                }
            }
        }
    }

    // MARK: - Scrubbing

    func beginScrubbing() {
        isScrubbing = true
    }

    func endScrubbing(at time: TimeInterval) {
        isScrubbing = false
        Haptics.light()
        seek(to: time)
    }

    func seek(to time: TimeInterval) {
        let maxTime = progress.duration > 0 ? progress.duration : time
        let clamped = max(0, min(time, maxTime))
        let cmTime = CMTime(seconds: clamped, preferredTimescale: 600)
        progress.currentTime = clamped
        updateActiveLyric(for: clamped)
        player.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateNowPlayingPlaybackState()
            }
        }
    }

    // MARK: - Queue Management

    func playNext(_ track: Track) {
        Haptics.light()
        if queue.isEmpty {
            play(track: track)
            return
        }
        let insertIndex = min(currentIndex + 1, queue.count)
        queue.insert(track, at: insertIndex)
        originalQueue.append(track)
    }

    func appendToQueue(_ track: Track) {
        Haptics.light()
        if queue.isEmpty {
            play(track: track)
            return
        }
        queue.append(track)
        originalQueue.append(track)
    }

    func removeFromQueue(at offsets: IndexSet) {
        let removingCurrent = offsets.contains(currentIndex)
        let priorBeforeCurrent = offsets.filter { $0 < currentIndex }.count
        queue.remove(atOffsets: offsets)
        currentIndex = max(0, currentIndex - priorBeforeCurrent)

        if queue.isEmpty {
            clearQueue()
            return
        }

        if removingCurrent {
            currentIndex = min(currentIndex, queue.count - 1)
            startPlayback(at: currentIndex, resumeTime: 0, forceRefresh: false)
        }
    }

    func moveQueue(from source: IndexSet, to destination: Int) {
        let currentId = currentTrack?.id
        queue.move(fromOffsets: source, toOffset: destination)
        if let currentId, let updatedIndex = queue.firstIndex(where: { $0.id == currentId }) {
            currentIndex = updatedIndex
        }
    }

    func clearQueue() {
        loadTask?.cancel()
        lyricsTask?.cancel()
        relatedTask?.cancel()
        player.removeAllItems()
        queue.removeAll()
        originalQueue.removeAll()
        currentTrack = nil
        currentArtworkCandidates = []
        currentIndex = -1
        isPlaying = false
        isBuffering = false
        progress.currentTime = 0
        progress.duration = 0
        lyricState.activeLyricIndex = nil
        lyricState.lyricsOffset = 0
        beatPulse.beatIntensity = 0
        expectedTrackDuration = 0
        lyrics = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func toggleShuffle() {
        Haptics.selection()
        shuffleEnabled.toggle()
        guard let current = currentTrack else { return }
        if shuffleEnabled {
            var remaining = queue.filter { $0.id != current.id }
            remaining.shuffle()
            queue = [current] + remaining
            currentIndex = 0
        } else if !originalQueue.isEmpty {
            queue = originalQueue
            currentIndex = queue.firstIndex(where: { $0.id == current.id }) ?? 0
        }
    }

    func cycleRepeatMode() {
        Haptics.selection()
        repeatMode = repeatMode.next
    }

    // MARK: - Stream Loading, HD Artwork Upgrade, Beat Tap & 2x-Duration Fix

    private func startPlayback(at index: Int, resumeTime: TimeInterval, forceRefresh: Bool) {
        guard queue.indices.contains(index) else { return }
        let track = queue[index]

        activateAudioSessionIfNeeded()
        loadTask?.cancel()
        itemStatusCancellable?.cancel()

        currentTrack = track
        currentArtworkCandidates = track.highResArtworkCandidates
        errorMessage = nil
        isBuffering = true
        hasHandledEndForCurrentItem = false
        beatPulse.beatIntensity = 0
        player.volume = 1.0

        if resumeTime == 0 {
            progress.currentTime = 0
            let initialDur = Double(track.durationSeconds ?? 0)
            progress.duration = initialDur
            expectedTrackDuration = initialDur
            hasRetriedExpiredStream = false
            cachedArtworkImage = nil
            lyricState.lyricsOffset = library.lyricsOffset(for: track.id)
            library.recordPlay(track)
            if let knownDuration = track.durationSeconds, knownDuration > 0 {
                loadLyrics(for: track, resolvedDuration: knownDuration)
            } else {
                lyricsTask?.cancel()
                lyrics = nil
                lyricState.activeLyricIndex = nil
                isLoadingLyrics = true
            }
            loadNowPlayingArtwork(for: track, candidates: track.highResArtworkCandidates)
        }

        updateNowPlayingMetadata(for: track)

        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let stream = try await InnerTubeService.shared.resolveStream(
                    videoId: track.id,
                    forceRefresh: forceRefresh
                )
                guard !Task.isCancelled else { return }

                // Prioritize verified HD thumbnail from /youtubei/v1/player videoDetails.thumbnail (e.g. hq720.jpg 1280x720)
                if let playerThumb = stream.artworkURL, let playerURL = URL(string: playerThumb) {
                    var upgraded: [URL] = []
                    if let maxres = URL(string: "https://i.ytimg.com/vi/\(track.id)/maxresdefault.jpg") {
                        upgraded.append(maxres)
                    }
                    upgraded.append(playerURL)
                    for url in track.highResArtworkCandidates where !upgraded.contains(url) {
                        upgraded.append(url)
                    }
                    self.currentArtworkCandidates = upgraded
                    self.loadNowPlayingArtwork(for: track, candidates: upgraded)
                }

                if let streamDuration = stream.durationSeconds, streamDuration > 0 {
                    let exact = Double(streamDuration)
                    self.expectedTrackDuration = exact
                    self.progress.duration = exact
                    let prevDur = track.durationSeconds ?? 0
                    if prevDur <= 0 || abs(streamDuration - prevDur) > 2 {
                        self.loadLyrics(for: track, resolvedDuration: streamDuration)
                    }
                } else if self.lyrics == nil {
                    self.loadLyrics(for: track, resolvedDuration: track.durationSeconds)
                }

                let item = AVPlayerItem(url: stream.url)
                item.preferredForwardBufferDuration = 12
                AudioBeatAnalyzer.attachTap(to: item) { [weak self] level in
                    Task { @MainActor [weak self] in
                        guard let self, self.isPlaying else { return }
                        self.beatPulse.beatIntensity = level
                    }
                }

                self.observeItemStatus(item, track: track, resumeTime: resumeTime)
                self.player.removeAllItems()
                self.player.replaceCurrentItem(with: item)

                self.player.playImmediately(atRate: self.playbackRate)
                self.isPlaying = true
                self.updateNowPlayingMetadata(for: track)
            } catch {
                guard !Task.isCancelled else { return }
                self.isBuffering = false
                self.isPlaying = false
                self.errorMessage = error.localizedDescription
            }
        }
    }

    private func observeItemStatus(_ item: AVPlayerItem, track: Track, resumeTime: TimeInterval) {
        itemStatusCancellable = item.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                switch status {
                case .readyToPlay:
                    self.isBuffering = false
                    let itemDur = item.duration.seconds
                    if itemDur.isFinite && itemDur > 0 {
                        if self.expectedTrackDuration <= 0 {
                            self.expectedTrackDuration = itemDur
                            self.progress.duration = itemDur
                        } else if itemDur < self.expectedTrackDuration * 1.15 && itemDur > self.expectedTrackDuration * 0.85 {
                            self.progress.duration = itemDur
                        } else {
                            self.progress.duration = self.expectedTrackDuration
                        }
                    }
                    if resumeTime > 0.5 {
                        self.seek(to: resumeTime)
                    }
                    self.updateNowPlayingMetadata(for: track)
                case .failed:
                    self.isBuffering = false
                    self.handlePlaybackFailure(for: track, item: item)
                default:
                    break
                }
            }
    }

    private func handleTrackFinished() {
        guard !hasHandledEndForCurrentItem else { return }
        hasHandledEndForCurrentItem = true

        if sleepTimerOption == .endOfTrack {
            pause()
            player.volume = 1.0
            sleepTimerOption = .off
            sleepTimerRemaining = nil
            return
        }
        nextTrack()
    }

    private func handlePlaybackFailure(for track: Track, item: AVPlayerItem?) {
        let isForbidden = isHTTP403(item: item)
        if !hasRetriedExpiredStream && (isForbidden || item?.error != nil) {
            hasRetriedExpiredStream = true
            let resumeAt = progress.currentTime
            startPlayback(at: currentIndex, resumeTime: resumeAt, forceRefresh: true)
            return
        }
        isPlaying = false
        beatPulse.beatIntensity = 0
        errorMessage = item?.error?.localizedDescription ?? "Playback failed."
    }

    private func isHTTP403(item: AVPlayerItem?) -> Bool {
        if let events = item?.errorLog()?.events,
           events.contains(where: { $0.errorStatusCode == 403 || $0.errorStatusCode == -12660 }) {
            return true
        }
        if let err = item?.error as NSError? {
            if err.code == -12660 || err.code == 403 { return true }
            if let underlying = err.userInfo[NSUnderlyingErrorKey] as? NSError,
               underlying.code == 403 || underlying.code == -12660 {
                return true
            }
        }
        return false
    }

    private func fetchAutoRelated(for track: Track) {
        relatedTask?.cancel()
        relatedTask = Task { [weak self] in
            let related = await InnerTubeService.shared.fetchRelatedQueue(videoId: track.id)
            guard !Task.isCancelled, let self else { return }
            guard !related.isEmpty else { return }
            let existingIds = Set(self.queue.map(\.id))
            let additions = related.filter { !existingIds.contains($0.id) }
            self.queue.append(contentsOf: additions)
            self.originalQueue.append(contentsOf: additions)
        }
    }

    // MARK: - Synced Lyrics

    func nudgeLyricsOffset(by delta: TimeInterval) {
        guard let track = currentTrack else { return }
        Haptics.selection()
        let next = min(max(((lyricState.lyricsOffset + delta) * 4.0).rounded() / 4.0, -15.0), 15.0)
        lyricState.lyricsOffset = next
        library.setLyricsOffset(next, for: track.id)
        updateActiveLyric(for: progress.currentTime)
    }

    func resetLyricsOffset() {
        guard let track = currentTrack else { return }
        Haptics.light()
        lyricState.lyricsOffset = 0
        library.setLyricsOffset(0, for: track.id)
        updateActiveLyric(for: progress.currentTime)
    }

    private func loadLyrics(for track: Track, resolvedDuration: Int? = nil) {
        lyricsTask?.cancel()
        lyrics = nil
        lyricState.activeLyricIndex = nil
        isLoadingLyrics = true

        lyricsTask = Task { [weak self] in
            let fetched = await LyricsService.shared.fetchLyrics(for: track, resolvedDuration: resolvedDuration)
            guard !Task.isCancelled, let self else { return }
            guard self.currentTrack?.id == track.id else { return }
            self.lyrics = fetched
            self.isLoadingLyrics = false
            self.updateActiveLyric(for: self.progress.currentTime)
        }
    }

    private func updateActiveLyric(for time: TimeInterval) {
        guard let lyrics, lyrics.isSynced, !lyrics.lines.isEmpty else {
            if lyricState.activeLyricIndex != nil {
                lyricState.activeLyricIndex = nil
            }
            return
        }
        // Strict zero-bias lookup: active line is always the last line whose timestamp <= currentTime + offset.
        let effectiveTime = time + lyricState.lyricsOffset
        let result = lyrics.lines.lastIndex(where: { $0.time <= effectiveTime })
        if lyricState.activeLyricIndex != result {
            lyricState.activeLyricIndex = result
        }
    }

    // MARK: - Lazy Audio Session

    private func activateAudioSessionIfNeeded() {
        let session = AVAudioSession.sharedInstance()
        do {
            if !isAudioSessionConfigured {
                try session.setCategory(.playback, mode: .default, options: [])
                isAudioSessionConfigured = true
            }
            try session.setActive(true)
        } catch {
            errorMessage = "Audio session error: \(error.localizedDescription)"
        }
    }

    private func observePlayer() {
        let interval = CMTime(seconds: 0.05, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] cmTime in
            Task { @MainActor [weak self] in
                guard let self, !self.isScrubbing else { return }
                let sec = cmTime.seconds
                guard sec.isFinite && sec >= 0 else { return }

                if self.expectedTrackDuration > 5 && sec >= self.expectedTrackDuration - 0.35 && self.isPlaying {
                    self.progress.currentTime = self.expectedTrackDuration
                    self.handleTrackFinished()
                    return
                }

                let clamped = self.progress.duration > 0 ? min(sec, self.progress.duration) : sec
                self.progress.currentTime = clamped
                self.updateActiveLyric(for: clamped)

                if self.sleepTimerOption == .endOfTrack && self.progress.duration > 5 {
                    let rem = self.progress.duration - clamped
                    if rem <= 5.0 && rem >= 0 {
                        self.player.volume = max(0.0, min(1.0, Float(rem / 5.0)))
                    }
                }
            }
        }

        rateCancellable = player.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                switch status {
                case .playing:
                    if !self.isPlaying { self.isPlaying = true }
                    if self.isBuffering { self.isBuffering = false }
                case .waitingToPlayAtSpecifiedRate:
                    if !self.isBuffering { self.isBuffering = true }
                case .paused:
                    if self.isPlaying { self.isPlaying = false }
                    self.beatPulse.beatIntensity = 0
                @unknown default:
                    break
                }
                self.updateNowPlayingPlaybackState()
            }

        let endObs = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                guard let self,
                      let endedItem = notification.object as? AVPlayerItem,
                      endedItem == self.player.currentItem else { return }
                self.handleTrackFinished()
            }
        }

        let failObs = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                guard let self,
                      let failedItem = notification.object as? AVPlayerItem,
                      failedItem == self.player.currentItem,
                      let track = self.currentTrack else { return }
                self.handlePlaybackFailure(for: track, item: failedItem)
            }
        }

        let errorLogObs = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemNewErrorLogEntry,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                guard let self,
                      let item = notification.object as? AVPlayerItem,
                      item == self.player.currentItem,
                      let track = self.currentTrack,
                      self.isHTTP403(item: item) else { return }
                self.handlePlaybackFailure(for: track, item: item)
            }
        }

        let interruptObs = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                guard let self,
                      let info = notification.userInfo,
                      let typeVal = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(rawValue: typeVal) else { return }
                if type == .began {
                    self.pause()
                } else if type == .ended,
                          let optVal = info[AVAudioSessionInterruptionOptionKey] as? UInt,
                          AVAudioSession.InterruptionOptions(rawValue: optVal).contains(.shouldResume) {
                    self.resume()
                }
            }
        }

        let routeObs = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                guard let self,
                      let info = notification.userInfo,
                      let reasonVal = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
                      AVAudioSession.RouteChangeReason(rawValue: reasonVal) == .oldDeviceUnavailable else { return }
                self.pause()
            }
        }

        notificationObservers = [endObs, failObs, errorLogObs, interruptObs, routeObs]
    }

    // MARK: - Now Playing & Remote Commands

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.resume() }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.pause() }
            return .success
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.togglePlayPause() }
            return .success
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.nextTrack() }
            return .success
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.previousTrack() }
            return .success
        }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            Task { @MainActor [weak self] in self?.seek(to: posEvent.positionTime) }
            return .success
        }
    }

    private func loadNowPlayingArtwork(for track: Track, candidates: [URL]) {
        artworkTask?.cancel()
        guard !candidates.isEmpty else { return }
        artworkTask = Task { [weak self] in
            guard let image = await ImageCache.shared.loadImage(from: candidates),
                  !Task.isCancelled,
                  let self,
                  self.currentTrack?.id == track.id else { return }
            self.cachedArtworkImage = image
            self.updateNowPlayingMetadata(for: track)
        }
    }

    private func updateNowPlayingMetadata(for track: Track) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyPlaybackDuration: progress.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: progress.currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0.0
        ]
        if let album = track.album {
            info[MPMediaItemPropertyAlbumTitle] = album
        }
        if let image = cachedArtworkImage {
            let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func updateNowPlayingPlaybackState() {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = progress.currentTime
        info[MPMediaItemPropertyPlaybackDuration] = progress.duration
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? Double(playbackRate) : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
