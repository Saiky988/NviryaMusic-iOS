import AVFoundation
import Combine
import Foundation
import MediaPlayer
import UIKit

@MainActor
final class AudioPlayerManager: ObservableObject {
    @Published private(set) var currentTrack: Track?
    @Published private(set) var queue: [Track] = []
    @Published private(set) var currentIndex: Int = -1
    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var isBuffering: Bool = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var errorMessage: String?
    @Published private(set) var shuffleEnabled: Bool = false
    @Published private(set) var repeatMode: RepeatMode = .off

    @Published private(set) var lyrics: LyricsResult?
    @Published private(set) var isLoadingLyrics: Bool = false
    @Published private(set) var activeLyricIndex: Int?

    @Published var isShowingNowPlaying: Bool = false

    private let library: LibraryStore
    nonisolated(unsafe) private let player = AVQueuePlayer()
    nonisolated(unsafe) private var timeObserverToken: Any?
    nonisolated(unsafe) private var notificationObservers: [NSObjectProtocol] = []

    private var itemStatusCancellable: AnyCancellable?
    private var rateCancellable: AnyCancellable?
    private var loadTask: Task<Void, Never>?
    private var lyricsTask: Task<Void, Never>?
    private var relatedTask: Task<Void, Never>?
    private var artworkTask: Task<Void, Never>?

    private var originalQueue: [Track] = []
    private var hasRetriedExpiredStream: Bool = false
    private var isScrubbing: Bool = false
    private var cachedArtworkImage: UIImage?

    init(library: LibraryStore) {
        self.library = library
        configureAudioSession()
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
            fetchAutoRelated(for: track)
        }
        startPlayback(at: currentIndex, resumeTime: 0, forceRefresh: false)
    }

    func playQueueIndex(_ index: Int) {
        guard queue.indices.contains(index) else { return }
        currentIndex = index
        startPlayback(at: index, resumeTime: 0, forceRefresh: false)
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            resume()
        }
    }

    func pause() {
        player.pause()
        isPlaying = false
        updateNowPlayingPlaybackState()
    }

    func resume() {
        guard currentTrack != nil else { return }
        if player.currentItem == nil, queue.indices.contains(currentIndex) {
            startPlayback(at: currentIndex, resumeTime: currentTime, forceRefresh: false)
            return
        }
        try? AVAudioSession.sharedInstance().setActive(true)
        player.play()
        isPlaying = true
        updateNowPlayingPlaybackState()
    }

    func nextTrack() {
        guard !queue.isEmpty else { return }
        if repeatMode == .one {
            seek(to: 0)
            resume()
            return
        }
        let nextIdx = currentIndex + 1
        if queue.indices.contains(nextIdx) {
            currentIndex = nextIdx
            startPlayback(at: nextIdx, resumeTime: 0, forceRefresh: false)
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
        if currentTime > 3.5 {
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

    func beginScrubbing() {
        isScrubbing = true
    }

    func endScrubbing(at time: TimeInterval) {
        isScrubbing = false
        seek(to: time)
    }

    func seek(to time: TimeInterval) {
        let clamped = max(0, min(time, duration > 0 ? duration : time))
        let cmTime = CMTime(seconds: clamped, preferredTimescale: 600)
        currentTime = clamped
        updateActiveLyric(for: clamped)
        player.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateNowPlayingPlaybackState()
            }
        }
    }

    // MARK: - Queue Management

    func playNext(_ track: Track) {
        if queue.isEmpty {
            play(track: track)
            return
        }
        let insertIndex = min(currentIndex + 1, queue.count)
        queue.insert(track, at: insertIndex)
        originalQueue.append(track)
    }

    func appendToQueue(_ track: Track) {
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
            player.removeAllItems()
            currentTrack = nil
            currentIndex = -1
            isPlaying = false
            lyrics = nil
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

    func toggleShuffle() {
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
        repeatMode = repeatMode.next
    }

    // MARK: - Stream Loading & 403 Refresh

    private func startPlayback(at index: Int, resumeTime: TimeInterval, forceRefresh: Bool) {
        guard queue.indices.contains(index) else { return }
        let track = queue[index]

        loadTask?.cancel()
        itemStatusCancellable?.cancel()

        currentTrack = track
        errorMessage = nil
        isBuffering = true
        if resumeTime == 0 {
            currentTime = 0
            duration = Double(track.durationSeconds ?? 0)
            hasRetriedExpiredStream = false
            cachedArtworkImage = nil
            library.recordPlay(track)
            loadLyrics(for: track)
            loadNowPlayingArtwork(for: track)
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

                let item = AVPlayerItem(url: stream.url)
                if let streamDuration = stream.durationSeconds, streamDuration > 0 {
                    self.duration = Double(streamDuration)
                }

                self.observeItemStatus(item, track: track, resumeTime: resumeTime)
                self.player.removeAllItems()
                self.player.replaceCurrentItem(with: item)

                try? AVAudioSession.sharedInstance().setActive(true)
                self.player.play()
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
                        self.duration = itemDur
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

    private func handlePlaybackFailure(for track: Track, item: AVPlayerItem?) {
        let isForbidden = isHTTP403(item: item)
        if !hasRetriedExpiredStream && (isForbidden || item?.error != nil) {
            hasRetriedExpiredStream = true
            let resumeAt = currentTime
            startPlayback(at: currentIndex, resumeTime: resumeAt, forceRefresh: true)
            return
        }
        isPlaying = false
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
            guard self.currentTrack?.id == track.id, !related.isEmpty else { return }
            let existingIds = Set(self.queue.map(\.id))
            let additions = related.filter { !existingIds.contains($0.id) }
            self.queue.append(contentsOf: additions)
            self.originalQueue.append(contentsOf: additions)
        }
    }

    // MARK: - Synced Lyrics

    private func loadLyrics(for track: Track) {
        lyricsTask?.cancel()
        lyrics = nil
        activeLyricIndex = nil
        isLoadingLyrics = true

        lyricsTask = Task { [weak self] in
            let fetched = await LyricsService.shared.fetchLyrics(for: track)
            guard !Task.isCancelled, let self else { return }
            guard self.currentTrack?.id == track.id else { return }
            self.lyrics = fetched
            self.isLoadingLyrics = false
            self.updateActiveLyric(for: self.currentTime)
        }
    }

    private func updateActiveLyric(for time: TimeInterval) {
        guard let lyrics, lyrics.isSynced, !lyrics.lines.isEmpty else {
            activeLyricIndex = nil
            return
        }
        let adjusted = time + 0.15
        var low = 0
        var high = lyrics.lines.count - 1
        var result: Int?

        while low <= high {
            let mid = (low + high) / 2
            if lyrics.lines[mid].time <= adjusted {
                result = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        if activeLyricIndex != result {
            activeLyricIndex = result
        }
    }

    // MARK: - Observers & Audio Session

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            errorMessage = "Audio session error: \(error.localizedDescription)"
        }
    }

    private func observePlayer() {
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] cmTime in
            Task { @MainActor [weak self] in
                guard let self, !self.isScrubbing else { return }
                let sec = cmTime.seconds
                if sec.isFinite && sec >= 0 {
                    self.currentTime = sec
                    self.updateActiveLyric(for: sec)
                }
            }
        }

        rateCancellable = player.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                switch status {
                case .playing:
                    self.isPlaying = true
                    self.isBuffering = false
                case .waitingToPlayAtSpecifiedRate:
                    self.isBuffering = true
                case .paused:
                    self.isPlaying = false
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
                self.nextTrack()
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

    private func loadNowPlayingArtwork(for track: Track) {
        artworkTask?.cancel()
        guard let url = track.highResArtworkURL else { return }
        artworkTask = Task { [weak self] in
            guard let image = await ImageCache.shared.loadImage(from: url),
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
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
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
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPMediaItemPropertyPlaybackDuration] = duration
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
