import AVFoundation
import AVKit
import Combine
import MediaPlayer
import SwiftUI

struct NowPlayingSheet: View {
    private enum PanelMode {
        case artwork
        case lyrics
        case queue
    }

    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    @State private var panelMode: PanelMode = .artwork
    @State private var ambientImage: UIImage?
    @State private var dismissDragOffset: CGFloat = 0
    @State private var lyricsControlsVisible: Bool = true
    @State private var hideControlsTask: Task<Void, Never>?

    private var showBottomControls: Bool {
        panelMode != .lyrics || lyricsControlsVisible
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.white.opacity(0.38))
                .frame(width: 38, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .gesture(dismissDragGesture)

            if panelMode != .artwork {
                compactHeader
                    .padding(.horizontal, 24)
                    .padding(.top, 6)
                    .padding(.bottom, 8)
                    .gesture(dismissDragGesture)
            }

            Group {
                switch panelMode {
                case .artwork:
                    artworkPanel
                        .gesture(dismissDragGesture)
                case .lyrics:
                    SyncedLyricsPanel(
                        progress: player.progress,
                        lyrics: player.lyrics,
                        isLoading: player.isLoadingLyrics,
                        isPlaying: player.isPlaying,
                        controlsVisible: lyricsControlsVisible,
                        onSeek: { time in
                            player.seek(to: time)
                            scheduleLyricsControlsAutoHide()
                        },
                        onUserInteraction: {
                            revealLyricsControls()
                        }
                    )
                case .queue:
                    queuePanel
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            if showBottomControls {
                VStack(spacing: 0) {
                    if let errorMessage = player.errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(Color.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Color.red.opacity(0.75), in: Capsule())
                            .padding(.horizontal, 24)
                            .padding(.bottom, 8)
                    }

                    AppleMusicScrubber(
                        progress: player.progress,
                        onBeginScrub: {
                            player.beginScrubbing()
                            cancelLyricsAutoHide()
                        },
                        onEndScrub: { time in
                            player.endScrubbing(at: time)
                            if panelMode == .lyrics {
                                scheduleLyricsControlsAutoHide()
                            }
                        }
                    )
                    .padding(.horizontal, 26)
                    .padding(.top, 6)

                    transportControls
                        .padding(.horizontal, 26)
                        .padding(.top, 18)

                    AppleMusicVolumeBar(onInteract: {
                        if panelMode == .lyrics {
                            scheduleLyricsControlsAutoHide()
                        }
                    })
                    .padding(.horizontal, 26)
                    .padding(.top, 20)

                    bottomBar
                        .padding(.horizontal, 36)
                        .padding(.top, 14)
                        .padding(.bottom, 16)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ambientBackdrop
                .ignoresSafeArea()
        }
        .offset(y: max(0, dismissDragOffset))
        .preferredColorScheme(.dark)
        .onChange(of: panelMode) { newMode in
            if newMode == .lyrics {
                revealLyricsControls()
            } else {
                cancelLyricsAutoHide()
                withAnimation(.easeInOut(duration: 0.25)) {
                    lyricsControlsVisible = true
                }
            }
        }
        .onChange(of: player.isPlaying) { playing in
            if panelMode == .lyrics {
                if playing {
                    scheduleLyricsControlsAutoHide()
                } else {
                    cancelLyricsAutoHide()
                    withAnimation(.easeInOut(duration: 0.3)) {
                        lyricsControlsVisible = true
                    }
                }
            }
        }
        .onDisappear {
            cancelLyricsAutoHide()
        }
        .task(id: player.currentTrack?.highResArtworkURL) {
            guard let url = player.currentTrack?.highResArtworkURL else {
                ambientImage = nil
                return
            }
            if let cached = ImageCache.shared.cachedBackdrop(for: url) {
                ambientImage = cached
                return
            }
            let loaded = await ImageCache.shared.loadAmbientBackdrop(from: url)
            withAnimation(.easeInOut(duration: 0.45)) {
                ambientImage = loaded
            }
        }
    }

    // MARK: - Drag-Down to Dismiss

    private var dismissDragGesture: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { value in
                if value.translation.height > 0 && abs(value.translation.height) > abs(value.translation.width) {
                    dismissDragOffset = value.translation.height
                }
            }
            .onEnded { value in
                if value.translation.height > 110 || value.predictedEndTranslation.height > 260 {
                    Haptics.light()
                    dismiss()
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                        dismissDragOffset = 0
                    }
                }
            }
    }

    // MARK: - 5-Second Auto-Hide Controls in Lyrics Mode

    private func revealLyricsControls() {
        withAnimation(.easeInOut(duration: 0.32)) {
            lyricsControlsVisible = true
        }
        scheduleLyricsControlsAutoHide()
    }

    private func scheduleLyricsControlsAutoHide() {
        hideControlsTask?.cancel()
        guard panelMode == .lyrics && player.isPlaying else { return }
        hideControlsTask = Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard panelMode == .lyrics && player.isPlaying else { return }
                withAnimation(.easeInOut(duration: 0.45)) {
                    lyricsControlsVisible = false
                }
            }
        }
    }

    private func cancelLyricsAutoHide() {
        hideControlsTask?.cancel()
        hideControlsTask = nil
    }

    // MARK: - Zero-Lag Pre-Blurred Ambient Backdrop

    private var ambientBackdrop: some View {
        GeometryReader { geo in
            ZStack {
                Color(red: 0.11, green: 0.11, blue: 0.13)

                if let ambientImage {
                    Image(uiImage: ambientImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.14),
                        Color.black.opacity(0.24),
                        Color.black.opacity(0.42)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }

    // MARK: - Compact Header (Lyrics & Queue Modes)

    private var compactHeader: some View {
        HStack(spacing: 12) {
            ArtworkImageView(url: player.currentTrack?.highResArtworkURL, size: 50, cornerRadius: 8)
                .shadow(color: Color.black.opacity(0.28), radius: 8, y: 3)

            VStack(alignment: .leading, spacing: 2) {
                Text(player.currentTrack?.title ?? "")
                    .font(.headline)
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                Text(player.currentTrack?.artist ?? "")
                    .font(.subheadline)
                    .foregroundStyle(Color.white.opacity(0.72))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trackActionButtons
        }
    }

    // MARK: - Artwork Panel (Apple Music Edge-Feathered Hero Layout)

    private var artworkPanel: some View {
        GeometryReader { geo in
            let maxSide = min(geo.size.width - 44, max(210, geo.size.height - 90), 350)
            VStack(spacing: 0) {
                Spacer(minLength: 6)

                ArtworkImageView(
                    url: player.currentTrack?.highResArtworkURL,
                    size: maxSide,
                    cornerRadius: 16
                )
                .scaleEffect(player.isPlaying ? 1.0 : 0.86)
                .shadow(
                    color: Color.black.opacity(player.isPlaying ? 0.38 : 0.22),
                    radius: player.isPlaying ? 26 : 12,
                    y: player.isPlaying ? 14 : 6
                )
                .animation(.spring(response: 0.48, dampingFraction: 0.78), value: player.isPlaying)

                Spacer(minLength: 14)

                if let track = player.currentTrack {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(track.title)
                                .font(.title3.bold())
                                .foregroundStyle(Color.white)
                                .lineLimit(1)

                            Text(track.artist)
                                .font(.body)
                                .foregroundStyle(Color.white.opacity(0.72))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        trackActionButtons
                    }
                    .padding(.horizontal, 26)
                    .padding(.bottom, 10)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    @ViewBuilder
    private var trackActionButtons: some View {
        if let track = player.currentTrack {
            HStack(spacing: 10) {
                Button {
                    Haptics.medium()
                    library.toggleFavorite(track)
                } label: {
                    Image(systemName: library.isFavorite(track) ? "star.fill" : "star")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.16), in: Circle())
                }
                .buttonStyle(.plain)

                Menu {
                    Menu {
                        ForEach(AudioPlayerManager.supportedRates, id: \.self) { rate in
                            Button {
                                player.setPlaybackRate(rate)
                            } label: {
                                HStack {
                                    Text(String(format: "%.2gx", rate))
                                    if player.playbackRate == rate {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Label("Playback Speed", systemImage: "gauge.with.needle")
                    }

                    Menu {
                        ForEach(SleepTimerOption.presets) { option in
                            Button {
                                player.setSleepTimer(option)
                            } label: {
                                HStack {
                                    Text(option.label)
                                    if player.sleepTimerOption == option {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Label(
                            player.sleepTimerRemaining.map { "Sleep Timer (\(Track.formatTime($0)))" }
                                ?? (player.sleepTimerOption == .endOfTrack ? "Sleep Timer (End of Track)" : "Sleep Timer"),
                            systemImage: "moon.zzz"
                        )
                    }

                    if !library.playlists.isEmpty {
                        Menu {
                            ForEach(library.playlists) { playlist in
                                Button {
                                    Haptics.light()
                                    library.addTrack(track, toPlaylist: playlist.id)
                                } label: {
                                    Label(playlist.name, systemImage: "music.note.list")
                                }
                            }
                        } label: {
                            Label("Add to Playlist", systemImage: "plus.square.on.square")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.16), in: Circle())
                }
            }
        }
    }

    // MARK: - Queue Panel with Soft Top/Bottom Fade Mask

    private var queuePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                queueTogglePill(icon: "shuffle", isActive: player.shuffleEnabled) {
                    player.toggleShuffle()
                }
                queueTogglePill(icon: player.repeatMode.iconName, isActive: player.repeatMode != .off) {
                    player.cycleRepeatMode()
                }
                queueTogglePill(icon: "infinity", isActive: player.autoplayEnabled) {
                    player.toggleAutoplay()
                }
            }
            .padding(.horizontal, 24)

            HStack {
                Text("Playing Next")
                    .font(.headline)
                    .foregroundStyle(Color.white)
                Spacer()
                if !player.queue.isEmpty {
                    Button("Clear") {
                        Haptics.medium()
                        player.clearQueue()
                        dismiss()
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 2)

            List {
                ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                    let isCurrent = index == player.currentIndex
                    Button {
                        player.playQueueIndex(index)
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkImageView(url: track.highResArtworkURL, size: 46, cornerRadius: 7)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.title)
                                    .font(.body.weight(isCurrent ? .semibold : .regular))
                                    .foregroundStyle(isCurrent ? Brand.accent : Color.white)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.subheadline)
                                    .foregroundStyle(Color.white.opacity(0.68))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Image(systemName: "line.3.horizontal")
                                .font(.subheadline)
                                .foregroundStyle(Color.white.opacity(0.38))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 6, leading: 24, bottom: 6, trailing: 24))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                .onDelete { offsets in
                    player.removeFromQueue(at: offsets)
                }
                .onMove { source, destination in
                    player.moveQueue(from: source, to: destination)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .black, location: 0.05),
                        .init(color: .black, location: 0.90),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func queueTogglePill(icon: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(isActive ? Color.black : Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(
                    isActive ? Color.white : Color.white.opacity(0.16),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Transport Controls

    private var transportControls: some View {
        HStack(spacing: 48) {
            Button {
                player.previousTrack()
                if panelMode == .lyrics { scheduleLyricsControlsAutoHide() }
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.plain)

            Button {
                player.togglePlayPause()
                if panelMode == .lyrics { scheduleLyricsControlsAutoHide() }
            } label: {
                Group {
                    if player.isBuffering {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(1.3)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 44, weight: .bold))
                            .foregroundStyle(Color.white)
                    }
                }
                .frame(width: 56, height: 56)
            }
            .buttonStyle(.plain)

            Button {
                player.nextTrack()
                if panelMode == .lyrics { scheduleLyricsControlsAutoHide() }
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Bottom Bar (Lyrics, AirPlay, Queue)

    private var bottomBar: some View {
        HStack {
            Button {
                Haptics.selection()
                withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                    panelMode = (panelMode == .lyrics) ? .artwork : .lyrics
                }
            } label: {
                Image(systemName: panelMode == .lyrics ? "quote.bubble.fill" : "quote.bubble")
                    .font(.title3)
                    .foregroundStyle(panelMode == .lyrics ? Color.black : Color.white.opacity(0.75))
                    .frame(width: 40, height: 34)
                    .background(
                        panelMode == .lyrics ? Color.white : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
            }
            .buttonStyle(.plain)

            Spacer()

            AirPlayRoutePicker()
                .frame(width: 36, height: 34)

            Spacer()

            Button {
                Haptics.selection()
                withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                    panelMode = (panelMode == .queue) ? .artwork : .queue
                }
            } label: {
                Image(systemName: "list.bullet")
                    .font(.title3)
                    .foregroundStyle(panelMode == .queue ? Color.black : Color.white.opacity(0.75))
                    .frame(width: 40, height: 34)
                    .background(
                        panelMode == .queue ? Color.white : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Isolated Apple Music Capsule Scrubber

private struct AppleMusicScrubber: View {
    @ObservedObject var progress: PlaybackProgressStore
    let onBeginScrub: () -> Void
    let onEndScrub: (TimeInterval) -> Void

    @State private var isDragging: Bool = false
    @State private var dragProgress: Double = 0

    var body: some View {
        let total = max(progress.duration, 1)
        let current = isDragging ? dragProgress * total : progress.currentTime
        let ratio = min(max(current / total, 0), 1)

        VStack(spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.24))
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(isDragging ? 1.0 : 0.88))
                        .frame(width: max(0, geo.size.width * ratio))
                }
                .frame(height: isDragging ? 9 : 6)
                .frame(maxHeight: .infinity, alignment: .center)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !isDragging {
                                isDragging = true
                                onBeginScrub()
                            }
                            let pct = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                            dragProgress = pct
                        }
                        .onEnded { value in
                            let pct = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                            dragProgress = pct
                            isDragging = false
                            onEndScrub(pct * total)
                        }
                )
                .animation(.easeOut(duration: 0.16), value: isDragging)
            }
            .frame(height: 20)

            HStack {
                Text(Track.formatTime(current))
                Spacer()
                Text("-\(Track.formatTime(max(0, total - current)))")
            }
            .font(.caption2.monospacedDigit().weight(.medium))
            .foregroundStyle(Color.white.opacity(0.62))
        }
    }
}

// MARK: - Knobless Apple Music Capsule Volume Bar

private final class VolumeBridge: ObservableObject {
    @Published var volume: Double = Double(AVAudioSession.sharedInstance().outputVolume)
    private var observer: NSKeyValueObservation?
    weak var systemSlider: UISlider?

    init() {
        observer = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) { [weak self] _, change in
            guard let value = change.newValue else { return }
            DispatchQueue.main.async {
                self?.volume = Double(value)
            }
        }
    }

    func setVolume(_ value: Double) {
        let clamped = min(max(value, 0), 1)
        volume = clamped
        systemSlider?.setValue(Float(clamped), animated: false)
    }
}

private struct HiddenVolumeBridgeView: UIViewRepresentable {
    let bridge: VolumeBridge

    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 1, height: 1))
        view.alpha = 0.001
        if let slider = view.subviews.compactMap({ $0 as? UISlider }).first {
            bridge.systemSlider = slider
        }
        return view
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {
        if bridge.systemSlider == nil,
           let slider = uiView.subviews.compactMap({ $0 as? UISlider }).first {
            bridge.systemSlider = slider
        }
    }
}

private struct AppleMusicVolumeBar: View {
    let onInteract: () -> Void
    @StateObject private var bridge = VolumeBridge()
    @State private var isDragging: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "speaker.fill")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.62))

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.24))
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(isDragging ? 1.0 : 0.86))
                        .frame(width: max(0, geo.size.width * bridge.volume))
                }
                .frame(height: isDragging ? 9 : 6)
                .frame(maxHeight: .infinity, alignment: .center)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            isDragging = true
                            let pct = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                            bridge.setVolume(pct)
                            onInteract()
                        }
                        .onEnded { value in
                            let pct = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                            bridge.setVolume(pct)
                            isDragging = false
                            onInteract()
                        }
                )
                .animation(.easeOut(duration: 0.16), value: isDragging)
            }
            .frame(height: 22)

            Image(systemName: "speaker.wave.3.fill")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.62))
        }
        .background(HiddenVolumeBridgeView(bridge: bridge).frame(width: 1, height: 1))
    }
}

// MARK: - Elastic Apple Music Synced Lyrics Panel with Soft Edge Fade & Word-Progress Highlight

private struct SyncedLyricsPanel: View {
    @ObservedObject var progress: PlaybackProgressStore
    let lyrics: LyricsResult?
    let isLoading: Bool
    let isPlaying: Bool
    let controlsVisible: Bool
    let onSeek: (TimeInterval) -> Void
    let onUserInteraction: () -> Void

    var body: some View {
        Group {
            if isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(.white)
                    Text("Loading Lyrics...")
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.7))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let lyrics, !lyrics.lines.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 26) {
                            if lyrics.isSynced,
                               let firstTime = lyrics.lines.first?.time,
                               firstTime > 2.0,
                               progress.activeLyricIndex == nil {
                                IntroPulseDots(isPlaying: isPlaying)
                                    .padding(.top, 12)
                                    .id(-1)
                            }

                            ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { index, line in
                                let activeIdx = progress.activeLyricIndex
                                let isActive = lyrics.isSynced && activeIdx == index
                                let distance = activeIdx.map { abs($0 - index) } ?? (index + 1)
                                let nextTime: TimeInterval = {
                                    if index + 1 < lyrics.lines.count {
                                        return lyrics.lines[index + 1].time
                                    }
                                    return max(progress.duration, line.time + 4.0)
                                }()

                                Button {
                                    if lyrics.isSynced {
                                        Haptics.light()
                                        onSeek(line.time)
                                    }
                                    onUserInteraction()
                                } label: {
                                    lyricLineView(
                                        line: line,
                                        isSynced: lyrics.isSynced,
                                        isActive: isActive,
                                        distance: distance,
                                        lineProgress: isActive ? lineProgress(start: line.time, end: nextTime) : 0
                                    )
                                }
                                .buttonStyle(.plain)
                                .id(index)
                            }

                            Text("Lyrics provided by \(lyrics.provider)")
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.4))
                                .padding(.top, 14)
                        }
                        .padding(.horizontal, 26)
                        .padding(.top, 26)
                        .padding(.bottom, controlsVisible ? 64 : 140)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 6).onChanged { _ in
                            onUserInteraction()
                        }
                    )
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .black, location: 0.08),
                                .init(color: .black, location: 0.85),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .onChange(of: progress.activeLyricIndex) { newIndex in
                        guard let newIndex else { return }
                        withAnimation(.spring(response: 0.62, dampingFraction: 0.82)) {
                            proxy.scrollTo(newIndex, anchor: UnitPoint(x: 0.5, y: 0.26))
                        }
                    }
                    .onAppear {
                        if let current = progress.activeLyricIndex {
                            proxy.scrollTo(current, anchor: UnitPoint(x: 0.5, y: 0.26))
                        }
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "quote.bubble")
                        .font(.system(size: 36))
                        .foregroundStyle(Color.white.opacity(0.5))
                    Text("No Lyrics Available")
                        .font(.headline)
                        .foregroundStyle(Color.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture {
                    onUserInteraction()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func lineProgress(start: TimeInterval, end: TimeInterval) -> Double {
        let span = max(0.6, end - start)
        return min(max((progress.currentTime - start) / span, 0), 1)
    }

    @ViewBuilder
    private func lyricLineView(
        line: LyricLine,
        isSynced: Bool,
        isActive: Bool,
        distance: Int,
        lineProgress: Double
    ) -> some View {
        let inactiveOpacity: Double = {
            if !isSynced { return 0.88 }
            switch distance {
            case 1: return 0.42
            case 2: return 0.28
            default: return 0.18
            }
        }()

        let blurRadius: CGFloat = {
            if !isSynced || isActive { return 0 }
            switch distance {
            case 1: return 0.7
            case 2: return 1.4
            default: return 2.0
            }
        }()

        Group {
            if isActive {
                karaokeText(line.text, progress: lineProgress)
            } else {
                Text(line.text)
                    .foregroundStyle(Color.white.opacity(inactiveOpacity))
            }
        }
        .font(.system(size: 29, weight: .bold))
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .blur(radius: blurRadius)
        .scaleEffect(isActive ? 1.03 : 0.98, anchor: .leading)
        .offset(y: isActive ? -2 : 0)
        .animation(.spring(response: 0.52, dampingFraction: 0.72), value: isActive)
    }

    private func karaokeText(_ text: String, progress: Double) -> Text {
        let words = text.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        guard words.count > 1 else {
            return Text(text).foregroundColor(Color.white)
        }
        let litCount = max(1, Int(ceil(progress * Double(words.count))))
        let litPart = words.prefix(litCount).joined(separator: " ")
        let restPart = words.dropFirst(litCount).joined(separator: " ")

        if restPart.isEmpty {
            return Text(litPart).foregroundColor(Color.white)
        }
        return Text(litPart + " ")
            .foregroundColor(Color.white)
            + Text(restPart)
            .foregroundColor(Color.white.opacity(0.45))
    }
}

private struct IntroPulseDots: View {
    let isPlaying: Bool
    @State private var pulse: Bool = false

    var body: some View {
        HStack(spacing: 9) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(Color.white)
                    .frame(width: 12, height: 12)
                    .scaleEffect(pulse ? 1.08 : 0.85)
                    .opacity(pulse ? 1.0 : 0.35)
                    .animation(
                        isPlaying
                            ? .easeInOut(duration: 0.75).repeatForever(autoreverses: true).delay(Double(i) * 0.18)
                            : .default,
                        value: pulse
                    )
            }
        }
        .onAppear {
            if isPlaying { pulse = true }
        }
    }
}

// MARK: - Native AirPlay Route Picker

private struct AirPlayRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = UIColor.white.withAlphaComponent(0.75)
        picker.activeTintColor = UIColor.white
        picker.prioritizesVideoDevices = false
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
