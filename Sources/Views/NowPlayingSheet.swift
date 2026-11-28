import SwiftUI

struct NowPlayingSheet: View {
    private enum PanelMode {
        case artwork
        case lyrics
        case queue
    }

    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var panelMode: PanelMode = .artwork
    @State private var scrubValue: Double = 0
    @State private var isDraggingSlider: Bool = false
    @State private var lastHapticBucket: Int = -1
    @State private var glowDrift: Bool = false
    @State private var shimmerPhase: CGFloat = -1.4

    var body: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.top, 14)
                .padding(.horizontal, 20)

            Group {
                switch panelMode {
                case .artwork:
                    artworkPanel
                case .lyrics:
                    lyricsPanel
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
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }

            scrubberSection
                .padding(.horizontal, 24)

            transportSection
                .padding(.horizontal, 24)
                .padding(.top, 14)

            bottomModeBar
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            backdropLayer
                .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
        .onChange(of: player.currentTime) { newTime in
            if !isDraggingSlider {
                scrubValue = newTime
            }
        }
        .onChange(of: player.currentTrack?.id) { _ in
            triggerArtworkGlint()
        }
        .onAppear {
            scrubValue = player.currentTime
            if settings.dynamicArtworkGlow && !reduceMotion {
                withAnimation(.easeInOut(duration: 8.0).repeatForever(autoreverses: true)) {
                    glowDrift = true
                }
            }
            triggerArtworkGlint()
        }
    }

    private func triggerArtworkGlint() {
        guard !reduceMotion else { return }
        shimmerPhase = -1.4
        withAnimation(.easeInOut(duration: 0.85)) {
            shimmerPhase = 1.6
        }
    }

    // MARK: - Dynamic Blurred Artwork Backdrop (Viewport-Constrained)

    private var backdropLayer: some View {
        GeometryReader { geo in
            let blurRadius = CGFloat(65.0 * settings.glassBlurIntensity)
            ZStack {
                Color(red: 0.07, green: 0.07, blue: 0.09)

                if let url = player.currentTrack?.highResArtworkURL {
                    ArtworkImageView(url: url, size: max(geo.size.width, geo.size.height) * 1.15, cornerRadius: 0)
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(settings.dynamicArtworkGlow && !reduceMotion ? (glowDrift ? 1.24 : 1.12) : 1.12)
                        .offset(
                            x: settings.dynamicArtworkGlow && !reduceMotion ? (glowDrift ? 18 : -18) : 0,
                            y: settings.dynamicArtworkGlow && !reduceMotion ? (glowDrift ? -22 : 18) : 0
                        )
                        .blur(radius: blurRadius)
                        .saturation(1.4)
                        .opacity(settings.dynamicArtworkGlow ? 0.62 : 0.42)
                }

                Rectangle()
                    .fill(.ultraThinMaterial)
                    .opacity(0.32)

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.28),
                        Color.black.opacity(0.36),
                        Color.black.opacity(0.62)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.light()
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            if panelMode != .artwork, let track = player.currentTrack {
                VStack(spacing: 2) {
                    Text(track.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.7))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            } else if let remaining = player.sleepTimerRemaining {
                sleepTimerBadge(text: Track.formatTime(remaining))
            } else if player.sleepTimerOption == .endOfTrack {
                sleepTimerBadge(text: "End of Track")
            }

            Spacer(minLength: 4)

            if let track = player.currentTrack {
                FavoriteBurstButton(
                    isFavorite: library.isFavorite(track),
                    tint: settings.accentTint.color
                ) {
                    library.toggleFavorite(track)
                }
            } else {
                Color.clear.frame(width: 36, height: 36)
            }
        }
    }

    private func sleepTimerBadge(text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "moon.zzz.fill")
                .font(.caption2)
            Text(text)
                .font(.caption.monospacedDigit().weight(.medium))
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.16), in: Capsule())
    }

    // MARK: - Artwork Panel

    private var artworkPanel: some View {
        GeometryReader { geo in
            let artSize = min(geo.size.width - 56, max(210, geo.size.height - 125), 320)
            VStack(spacing: 22) {
                Spacer(minLength: 6)

                ZStack {
                    ArtworkImageView(
                        url: player.currentTrack?.highResArtworkURL,
                        size: artSize,
                        cornerRadius: 20
                    )
                    .overlay {
                        if !reduceMotion {
                            LinearGradient(
                                colors: [
                                    .clear,
                                    Color.white.opacity(0.26),
                                    .clear
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .rotationEffect(.degrees(22))
                            .offset(x: shimmerPhase * artSize)
                            .allowsHitTesting(false)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.32),
                                        Color.white.opacity(0.06),
                                        Color.white.opacity(0.14)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
                }
                .scaleEffect(player.isPlaying ? 1.04 : 0.94)
                .shadow(
                    color: (settings.dynamicArtworkGlow ? settings.accentTint.color.opacity(0.30) : Color.black.opacity(0.45)),
                    radius: player.isPlaying ? 30 : 16,
                    y: player.isPlaying ? 16 : 8
                )
                .animation(.spring(response: 0.45, dampingFraction: 0.76), value: player.isPlaying)

                Spacer(minLength: 6)

                if let track = player.currentTrack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(track.title)
                            .font(.title2.bold())
                            .foregroundStyle(Color.white)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(track.artist)
                            .font(.body)
                            .foregroundStyle(Color.white.opacity(0.75))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 10)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    // MARK: - Synced Lyrics Panel (Zero Horizontal Clipping)

    private var lyricsPanel: some View {
        Group {
            if player.isLoadingLyrics {
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(.white)
                    Text("Fetching synced lyrics...")
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.75))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let lyrics = player.lyrics, !lyrics.lines.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 20) {
                            ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { index, line in
                                let isActive = lyrics.isSynced && player.activeLyricIndex == index
                                Button {
                                    if lyrics.isSynced {
                                        Haptics.light()
                                        player.seek(to: line.time)
                                    }
                                } label: {
                                    Text(line.text)
                                        .font(.system(
                                            size: isActive ? settings.lyricsFontSize.activeSize : settings.lyricsFontSize.inactiveSize,
                                            weight: isActive ? .bold : .semibold
                                        ))
                                        .foregroundStyle(isActive ? Color.white : Color.white.opacity(lyrics.isSynced ? 0.45 : 0.85))
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .blur(radius: (!isActive && lyrics.isSynced && settings.lyricsBlurInactive) ? 0.8 : 0)
                                        .shadow(
                                            color: isActive ? Color.white.opacity(0.35) : .clear,
                                            radius: isActive ? 10 : 0
                                        )
                                        .scaleEffect(isActive && !reduceMotion ? 1.04 : 1.0, anchor: .leading)
                                        .animation(.spring(response: 0.3, dampingFraction: 0.82), value: isActive)
                                }
                                .buttonStyle(.plain)
                                .id(index)
                            }

                            HStack {
                                Text("Source: \(lyrics.provider)")
                                Spacer()
                                Button("Reload") {
                                    Haptics.light()
                                    player.reloadLyrics()
                                }
                            }
                            .font(.caption)
                            .foregroundStyle(Color.white.opacity(0.5))
                            .padding(.top, 10)
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 28)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .clipped()
                    .onChange(of: player.activeLyricIndex) { newIndex in
                        guard let newIndex else { return }
                        withAnimation(.easeInOut(duration: 0.35)) {
                            proxy.scrollTo(newIndex, anchor: .center)
                        }
                    }
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "quote.bubble")
                        .font(.system(size: 36))
                        .foregroundStyle(Color.white.opacity(0.55))
                    Text("No Lyrics Available")
                        .font(.headline)
                        .foregroundStyle(Color.white)
                    Text("Checked enabled providers in Settings.")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.65))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 8)
    }

    // MARK: - Queue Panel (Zero Horizontal Clipping)

    private var queuePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Up Next")
                    .font(.headline)
                    .foregroundStyle(Color.white)
                Text("(\(player.queue.count))")
                    .font(.subheadline)
                    .foregroundStyle(Color.white.opacity(0.6))

                Spacer()

                if !player.queue.isEmpty {
                    Button {
                        Haptics.medium()
                        player.clearQueue()
                        dismiss()
                    } label: {
                        Text("Clear")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.85))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)

            List {
                ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                    let isCurrent = index == player.currentIndex
                    Button {
                        player.playQueueIndex(index)
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkImageView(url: track.highResArtworkURL, size: 44, cornerRadius: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.title)
                                    .font(.subheadline.weight(isCurrent ? .bold : .regular))
                                    .foregroundStyle(isCurrent ? settings.accentTint.color : Color.white)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.caption)
                                    .foregroundStyle(Color.white.opacity(0.68))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            if isCurrent {
                                LiveEqualizerView(
                                    isPlaying: player.isPlaying,
                                    color: settings.accentTint.color,
                                    barWidth: 2.5,
                                    maxHeight: 14
                                )
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                    .listRowBackground(Color.clear)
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

    // MARK: - Scrubber & Transport

    private var scrubberSection: some View {
        let maxDuration = max(player.duration, 1)
        let displayedTime = isDraggingSlider ? scrubValue : player.currentTime

        return VStack(spacing: 6) {
            Slider(
                value: Binding(
                    get: { min(displayedTime, maxDuration) },
                    set: { newVal in
                        scrubValue = newVal
                        let bucket = Int((newVal / maxDuration) * 20)
                        if isDraggingSlider && bucket != lastHapticBucket {
                            lastHapticBucket = bucket
                            Haptics.soft()
                        }
                    }
                ),
                in: 0...maxDuration,
                onEditingChanged: { editing in
                    isDraggingSlider = editing
                    if editing {
                        lastHapticBucket = -1
                        player.beginScrubbing()
                    } else {
                        player.endScrubbing(at: scrubValue)
                    }
                }
            )
            .tint(.white)

            HStack {
                Text(Track.formatTime(displayedTime))
                Spacer()
                Text(settings.audioQuality.shortLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.10), in: Capsule())
                Spacer()
                Text("-\(Track.formatTime(max(0, maxDuration - displayedTime)))")
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(Color.white.opacity(0.68))
        }
    }

    private var transportSection: some View {
        HStack(spacing: 30) {
            Button {
                player.toggleShuffle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(player.shuffleEnabled ? settings.accentTint.color : Color.white.opacity(0.65))
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)

            Button {
                player.previousTrack()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.title)
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)

            Button {
                player.togglePlayPause()
            } label: {
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 66, height: 66)
                        .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                    if player.isBuffering {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title.weight(.bold))
                            .foregroundStyle(Color.black)
                            .offset(x: player.isPlaying ? 0 : 2)
                    }
                }
            }
            .buttonStyle(.plain)

            Button {
                player.nextTrack()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title)
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)

            Button {
                player.cycleRepeatMode()
            } label: {
                Image(systemName: player.repeatMode.iconName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(player.repeatMode != .off ? settings.accentTint.color : Color.white.opacity(0.65))
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Bottom Bar (Lyrics, Speed, Sleep Timer, Queue)

    private var bottomModeBar: some View {
        HStack(spacing: 20) {
            Button {
                Haptics.selection()
                withAnimation(.easeInOut(duration: 0.22)) {
                    panelMode = (panelMode == .lyrics) ? .artwork : .lyrics
                }
            } label: {
                Image(systemName: panelMode == .lyrics ? "quote.bubble.fill" : "quote.bubble")
                    .font(.title3)
                    .foregroundStyle(panelMode == .lyrics ? Color.white : Color.white.opacity(0.65))
                    .frame(width: 44, height: 36)
                    .background(
                        panelMode == .lyrics ? Color.white.opacity(0.2) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Lyrics")

            Button {
                player.cyclePlaybackRate()
            } label: {
                Text(String(format: "%.2gx", player.playbackRate))
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(player.playbackRate != 1.0 ? settings.accentTint.color : Color.white.opacity(0.75))
                    .frame(minWidth: 44, minHeight: 36)
                    .padding(.horizontal, 6)
                    .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Playback Speed")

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
                Image(systemName: player.sleepTimerOption == .off ? "timer" : "moon.zzz.fill")
                    .font(.title3)
                    .foregroundStyle(player.sleepTimerOption == .off ? Color.white.opacity(0.65) : settings.accentTint.color)
                    .frame(width: 44, height: 36)
                    .background(
                        player.sleepTimerOption != .off ? Color.white.opacity(0.16) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .accessibilityLabel("Sleep Timer")

            Button {
                Haptics.selection()
                withAnimation(.easeInOut(duration: 0.22)) {
                    panelMode = (panelMode == .queue) ? .artwork : .queue
                }
            } label: {
                Image(systemName: "list.bullet")
                    .font(.title3)
                    .foregroundStyle(panelMode == .queue ? Color.white : Color.white.opacity(0.65))
                    .frame(width: 44, height: 36)
                    .background(
                        panelMode == .queue ? Color.white.opacity(0.2) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Up Next Queue")
        }
    }
}
