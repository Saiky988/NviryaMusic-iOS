import AVKit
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

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.white.opacity(0.35))
                .frame(width: 38, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 8)

            if panelMode != .artwork {
                compactHeader
                    .padding(.horizontal, 24)
                    .padding(.top, 6)
                    .padding(.bottom, 10)
            }

            Group {
                switch panelMode {
                case .artwork:
                    artworkPanel
                case .lyrics:
                    SyncedLyricsPanel(
                        progress: player.progress,
                        lyrics: player.lyrics,
                        isLoading: player.isLoadingLyrics,
                        isPlaying: player.isPlaying,
                        onSeek: { player.seek(to: $0) }
                    )
                case .queue:
                    queuePanel
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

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
                onBeginScrub: { player.beginScrubbing() },
                onEndScrub: { player.endScrubbing(at: $0) }
            )
            .padding(.horizontal, 26)
            .padding(.top, 6)

            transportControls
                .padding(.horizontal, 26)
                .padding(.top, 20)

            volumeBar
                .padding(.horizontal, 26)
                .padding(.top, 22)

            bottomBar
                .padding(.horizontal, 36)
                .padding(.top, 16)
                .padding(.bottom, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ambientBackdrop
                .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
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

    // MARK: - Zero-Lag Pre-Blurred Ambient Backdrop

    private var ambientBackdrop: some View {
        GeometryReader { geo in
            ZStack {
                Color(red: 0.10, green: 0.10, blue: 0.12)

                if let ambientImage {
                    Image(uiImage: ambientImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.18),
                        Color.black.opacity(0.32),
                        Color.black.opacity(0.54)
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
                    .foregroundStyle(Color.white.opacity(0.7))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trackActionButtons
        }
    }

    // MARK: - Artwork Panel (Apple Music Layout)

    private var artworkPanel: some View {
        GeometryReader { geo in
            let maxSide = min(geo.size.width - 52, max(200, geo.size.height - 96), 340)
            VStack(spacing: 0) {
                Spacer(minLength: 10)

                ArtworkImageView(
                    url: player.currentTrack?.highResArtworkURL,
                    size: maxSide,
                    cornerRadius: 14
                )
                .scaleEffect(player.isPlaying ? 1.0 : 0.86)
                .shadow(
                    color: Color.black.opacity(player.isPlaying ? 0.42 : 0.24),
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

    // MARK: - Queue Panel (Apple Music Layout with 3 Pill Toggles)

    private var queuePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                queueTogglePill(
                    icon: "shuffle",
                    isActive: player.shuffleEnabled
                ) {
                    player.toggleShuffle()
                }

                queueTogglePill(
                    icon: player.repeatMode.iconName,
                    isActive: player.repeatMode != .off
                ) {
                    player.cycleRepeatMode()
                }

                queueTogglePill(
                    icon: "infinity",
                    isActive: player.autoplayEnabled
                ) {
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
                    .foregroundStyle(Color.white.opacity(0.7))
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
                                    .foregroundStyle(Color.white.opacity(0.65))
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
            .clipped()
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

    // MARK: - Transport Controls (Clean Apple Music Icons)

    private var transportControls: some View {
        HStack(spacing: 48) {
            Button {
                player.previousTrack()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.plain)

            Button {
                player.togglePlayPause()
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
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Volume Bar

    private var volumeBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "speaker.fill")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.65))

            SystemVolumeSlider()
                .frame(height: 28)

            Image(systemName: "speaker.wave.3.fill")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.65))
        }
    }

    // MARK: - Bottom Bar (Lyrics, AirPlay, Queue)

    private var bottomBar: some View {
        HStack {
            Button {
                Haptics.selection()
                withAnimation(.easeInOut(duration: 0.25)) {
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
                withAnimation(.easeInOut(duration: 0.25)) {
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

// MARK: - Isolated Apple Music Capsule Scrubber (Zero Parent Re-renders)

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
                        .fill(Color.white.opacity(isDragging ? 1.0 : 0.85))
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

// MARK: - Isolated Apple Music Synced Lyrics Panel

private struct SyncedLyricsPanel: View {
    @ObservedObject var progress: PlaybackProgressStore
    let lyrics: LyricsResult?
    let isLoading: Bool
    let isPlaying: Bool
    let onSeek: (TimeInterval) -> Void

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
                        LazyVStack(alignment: .leading, spacing: 24) {
                            if lyrics.isSynced,
                               let firstTime = lyrics.lines.first?.time,
                               firstTime > 2.5,
                               progress.activeLyricIndex == nil {
                                IntroPulseDots(isPlaying: isPlaying)
                                    .padding(.top, 8)
                            }

                            ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { index, line in
                                let isActive = lyrics.isSynced && progress.activeLyricIndex == index
                                Button {
                                    if lyrics.isSynced {
                                        Haptics.light()
                                        onSeek(line.time)
                                    }
                                } label: {
                                    Text(line.text)
                                        .font(.system(size: 27, weight: .bold))
                                        .foregroundStyle(
                                            isActive
                                                ? Color.white
                                                : Color.white.opacity(lyrics.isSynced ? 0.36 : 0.88)
                                        )
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .scaleEffect(isActive ? 1.03 : 1.0, anchor: .leading)
                                        .animation(.easeOut(duration: 0.25), value: isActive)
                                }
                                .buttonStyle(.plain)
                                .id(index)
                            }

                            Text("Lyrics provided by \(lyrics.provider)")
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.42))
                                .padding(.top, 12)
                        }
                        .padding(.horizontal, 26)
                        .padding(.vertical, 24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .clipped()
                    .onChange(of: progress.activeLyricIndex) { newIndex in
                        guard let newIndex else { return }
                        withAnimation(.easeInOut(duration: 0.4)) {
                            proxy.scrollTo(newIndex, anchor: .center)
                        }
                    }
                    .onAppear {
                        if let current = progress.activeLyricIndex {
                            proxy.scrollTo(current, anchor: .center)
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
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct IntroPulseDots: View {
    let isPlaying: Bool
    @State private var pulse: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(Color.white)
                    .frame(width: 11, height: 11)
                    .opacity(pulse ? 1.0 : 0.35)
                    .animation(
                        isPlaying
                            ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true).delay(Double(i) * 0.18)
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

// MARK: - Native UIKit System Volume & AirPlay Route Picker

private struct SystemVolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: .zero)
        view.tintColor = .white
        return view
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}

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
