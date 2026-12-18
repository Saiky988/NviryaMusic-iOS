import SwiftUI
import UIKit

// MARK: - 1. Poster Theme (Full-Bleed Editorial Poster, Portrait & Landscape)

struct PosterPlayerView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var audioFX: AudioFXManager
    @EnvironmentObject private var theme: PlayerThemeStore
    @ObservedObject var progress: PlaybackProgressStore

    let onClose: () -> Void
    let onOpenStudio: () -> Void
    let onOpenFX: () -> Void

    private var artworkCandidates: [URL] {
        player.currentArtworkCandidates.isEmpty
            ? (player.currentTrack?.highResArtworkCandidates ?? [])
            : player.currentArtworkCandidates
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            ZStack {
                ArtworkImageView(candidates: artworkCandidates, size: nil, cornerRadius: 0)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .ignoresSafeArea()

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.35),
                        Color.black.opacity(0.08),
                        Color.black.opacity(0.58),
                        Color.black.opacity(0.92)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    posterTopBar
                        .padding(.top, max(geo.safeAreaInsets.top, isLandscape ? 14 : 48))
                        .padding(.horizontal, 22)

                    Spacer()

                    if isLandscape {
                        HStack(alignment: .bottom, spacing: 28) {
                            posterTitleBlock
                                .frame(maxWidth: .infinity, alignment: .leading)
                            posterControlsBlock
                                .frame(width: min(360, geo.size.width * 0.44))
                        }
                        .padding(.horizontal, 28)
                        .padding(.bottom, max(geo.safeAreaInsets.bottom, 18))
                    } else {
                        VStack(alignment: .leading, spacing: 18) {
                            posterTitleBlock
                            posterControlsBlock
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, max(geo.safeAreaInsets.bottom, 28))
                    }
                }
            }
        }
    }

    private var posterTopBar: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            HStack(spacing: 10) {
                if let codec = player.audioCodecShortLabel {
                    Button(action: onOpenFX) {
                        Text(codec)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .tracking(0.6)
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.82), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }

                Button(action: onOpenStudio) {
                    Image(systemName: "paintpalette.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var posterTitleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text((player.currentTrack?.album ?? "NVIRYA POSTER").uppercased())
                .font(.caption2.weight(.bold))
                .tracking(2.0)
                .foregroundStyle(Color.white.opacity(0.68))
                .lineLimit(1)

            Text(player.currentTrack?.title ?? "Not Playing")
                .font(.system(size: 34, weight: .black, design: .rounded))
                .foregroundStyle(Color.white)
                .lineLimit(2)
                .minimumScaleFactor(0.75)

            HStack(spacing: 10) {
                Text(player.currentTrack?.artist ?? "")
                    .font(.headline.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.82))
                    .lineLimit(1)

                if let track = player.currentTrack {
                    Button {
                        Haptics.medium()
                        library.toggleFavorite(track)
                    } label: {
                        Image(systemName: library.isFavorite(track) ? "heart.fill" : "heart")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(library.isFavorite(track) ? Brand.accent : Color.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var posterControlsBlock: some View {
        VStack(spacing: 16) {
            WavySeekBarView(
                progress: progress,
                style: theme.seekBarStyle == .plain ? .plain : .wavy,
                isPlaying: player.isPlaying,
                onSeek: { player.seek(to: $0) }
            )

            HStack(spacing: 28) {
                Button {
                    Haptics.light()
                    player.toggleShuffle()
                } label: {
                    Image(systemName: "shuffle")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(player.shuffleEnabled ? Brand.accent : Color.white.opacity(0.72))
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.light()
                    player.previousTrack()
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.title2)
                        .foregroundStyle(Color.white)
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.medium()
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 58))
                        .foregroundStyle(Color.white)
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.light()
                    player.nextTrack()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.title2)
                        .foregroundStyle(Color.white)
                }
                .buttonStyle(.plain)

                Button(action: onOpenFX) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(audioFX.hasActiveEffects ? Brand.accent : Color.white.opacity(0.72))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 2. Timeline Theme (Editorial Time-Coded Studio Deck, Portrait & Landscape)

struct TimelinePlayerView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var audioFX: AudioFXManager
    @ObservedObject var progress: PlaybackProgressStore

    let onClose: () -> Void
    let onOpenStudio: () -> Void
    let onOpenFX: () -> Void

    private var artworkCandidates: [URL] {
        player.currentArtworkCandidates.isEmpty
            ? (player.currentTrack?.highResArtworkCandidates ?? [])
            : player.currentArtworkCandidates
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.05, green: 0.06, blue: 0.09), Color.black],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    timelineHeader
                        .padding(.top, max(geo.safeAreaInsets.top, isLandscape ? 12 : 48))
                        .padding(.horizontal, 22)

                    if isLandscape {
                        HStack(spacing: 28) {
                            ArtworkImageView(
                                candidates: artworkCandidates,
                                size: min(geo.size.height - 96, 220),
                                cornerRadius: 16
                            )
                            .shadow(color: Color.black.opacity(0.55), radius: 22, y: 10)

                            VStack(alignment: .leading, spacing: 14) {
                                timelineMetaAndClock
                                timelineRulerScrubber
                                timelineTransport
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .padding(.horizontal, 28)
                        .frame(maxHeight: .infinity)
                    } else {
                        Spacer(minLength: 12)
                        ArtworkImageView(
                            candidates: artworkCandidates,
                            size: min(geo.size.width - 72, 270),
                            cornerRadius: 18
                        )
                        .shadow(color: Brand.accent.opacity(0.24), radius: 28, y: 12)

                        Spacer(minLength: 18)

                        VStack(spacing: 16) {
                            timelineMetaAndClock
                            timelineRulerScrubber
                            timelineTransport
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, max(geo.safeAreaInsets.bottom, 28))
                    }
                }
            }
        }
    }

    private var timelineHeader: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.10), in: Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            Text("TIMELINE DECK")
                .font(.caption2.weight(.bold).monospaced())
                .tracking(2.0)
                .foregroundStyle(Color.white.opacity(0.55))

            Spacer()

            Button(action: onOpenStudio) {
                Image(systemName: "paintpalette.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color.white.opacity(0.85))
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.10), in: Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private var timelineMetaAndClock: some View {
        VStack(spacing: 6) {
            Text(formatPreciseTime(progress.currentTime))
                .font(.system(size: 38, weight: .bold, design: .monospaced))
                .foregroundStyle(Color.white)
                .monospacedDigit()

            Text(player.currentTrack?.title ?? "Not Playing")
                .font(.headline.weight(.bold))
                .foregroundStyle(Color.white)
                .lineLimit(1)

            HStack(spacing: 8) {
                Text(player.currentTrack?.artist ?? "")
                    .font(.subheadline)
                    .foregroundStyle(Color.white.opacity(0.65))
                    .lineLimit(1)

                if let codec = player.audioCodecShortLabel {
                    Text(codec)
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.9))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.75), lineWidth: 0.9)
                        )
                }
            }
        }
    }

    private var timelineRulerScrubber: some View {
        let fraction = progress.duration > 0 ? min(1, max(0, progress.currentTime / progress.duration)) : 0
        return GeometryReader { geo in
            let w = max(1, geo.size.width)
            ZStack(alignment: .leading) {
                Canvas { ctx, size in
                    let tickCount = 44
                    let step = size.width / CGFloat(tickCount)
                    let activeX = size.width * CGFloat(fraction)
                    for i in 0...tickCount {
                        let x = CGFloat(i) * step
                        let isMajor = i % 4 == 0
                        let tickH: CGFloat = isMajor ? 22 : 11
                        let rect = CGRect(x: x - 0.75, y: (size.height - tickH) * 0.5, width: 1.5, height: tickH)
                        let color = x <= activeX ? Brand.accent : Color.white.opacity(isMajor ? 0.35 : 0.16)
                        ctx.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(color))
                    }
                    let cursor = CGRect(x: activeX - 1.5, y: 2, width: 3, height: size.height - 4)
                    ctx.fill(Path(roundedRect: cursor, cornerRadius: 1.5), with: .color(Color.white))
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let ratio = min(1, max(0, value.location.x / w))
                        player.seek(to: Double(ratio) * progress.duration)
                    }
            )
        }
        .frame(height: 36)
    }

    private var timelineTransport: some View {
        HStack(spacing: 30) {
            Button {
                Haptics.light()
                player.previousTrack()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.title2)
                    .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)

            Button {
                Haptics.medium()
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 60, height: 60)
                    .background(Brand.accent, in: Circle())
            }
            .buttonStyle(.plain)

            Button {
                Haptics.light()
                player.nextTrack()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title2)
                    .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)

            Button(action: onOpenFX) {
                Image(systemName: "slider.horizontal.3")
                    .font(.title3)
                    .foregroundStyle(audioFX.hasActiveEffects ? Brand.accent : Color.white.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
    }

    private func formatPreciseTime(_ t: TimeInterval) -> String {
        let total = max(0, Int(t))
        let mins = total / 60
        let secs = total % 60
        let tenths = Int((max(0, t) - Double(total)) * 10)
        return String(format: "%02d:%02d.%d", mins, secs, tenths)
    }
}

// MARK: - 3. Lyrics Focus Theme (Kinetic Lyrics-First Full-Bleed Player)

struct LyricsFocusPlayerView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @ObservedObject var progress: PlaybackProgressStore
    @ObservedObject var lyricState: LyricsSyncStore

    let onClose: () -> Void
    let onOpenStudio: () -> Void
    let onOpenShare: () -> Void

    private var artworkCandidates: [URL] {
        player.currentArtworkCandidates.isEmpty
            ? (player.currentTrack?.highResArtworkCandidates ?? [])
            : player.currentArtworkCandidates
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            ZStack {
                ArtworkImageView(candidates: artworkCandidates, size: nil, cornerRadius: 0)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .blur(radius: 42)
                    .overlay(Color.black.opacity(0.62))
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    lyricsFocusHeader
                        .padding(.top, max(geo.safeAreaInsets.top, isLandscape ? 12 : 48))
                        .padding(.horizontal, 22)

                    ScrollViewReader { proxy in
                        ScrollView(showsIndicators: false) {
                            LazyVStack(alignment: .leading, spacing: 20) {
                                if let lyrics = player.lyrics, !lyrics.lines.isEmpty {
                                    ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { idx, line in
                                        let isActive = lyricState.activeLyricIndex == idx
                                        Button {
                                            Haptics.light()
                                            player.seek(to: max(0, line.time - lyricState.lyricsOffset))
                                        } label: {
                                            Text(line.text)
                                                .font(.system(size: isActive ? 30 : 22, weight: isActive ? .heavy : .bold, design: .rounded))
                                                .foregroundStyle(isActive ? Color.white : Color.white.opacity(0.32))
                                                .scaleEffect(isActive ? 1.0 : 0.96, anchor: .leading)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .animation(.spring(response: 0.34, dampingFraction: 0.82), value: isActive)
                                        }
                                        .buttonStyle(.plain)
                                        .id(idx)
                                    }
                                } else {
                                    Text(player.isLoadingLyrics ? "Loading synced lyrics..." : "No synced lyrics available for this track.")
                                        .font(.title3.weight(.semibold))
                                        .foregroundStyle(Color.white.opacity(0.55))
                                        .padding(.top, 60)
                                }
                            }
                            .padding(.horizontal, 26)
                            .padding(.vertical, 32)
                        }
                        .onChange(of: lyricState.activeLyricIndex) { active in
                            if let active {
                                withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                                    proxy.scrollTo(active, anchor: .center)
                                }
                            }
                        }
                    }

                    HStack(spacing: 24) {
                        Button {
                            Haptics.light()
                            player.previousTrack()
                        } label: {
                            Image(systemName: "backward.fill")
                                .font(.title3)
                                .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.plain)

                        Button {
                            Haptics.medium()
                            player.togglePlayPause()
                        } label: {
                            Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.system(size: 48))
                                .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.plain)

                        Button {
                            Haptics.light()
                            player.nextTrack()
                        } label: {
                            Image(systemName: "forward.fill")
                                .font(.title3)
                                .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 12)
                    .padding(.bottom, max(geo.safeAreaInsets.bottom, 16))
                }
            }
        }
    }

    private var lyricsFocusHeader: some View {
        HStack(spacing: 12) {
            Button(action: onClose) {
                Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)

            ArtworkImageView(candidates: artworkCandidates, size: 38, cornerRadius: 8)

            VStack(alignment: .leading, spacing: 1) {
                Text(player.currentTrack?.title ?? "Not Playing")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                Text(player.currentTrack?.artist ?? "")
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.68))
                    .lineLimit(1)
            }

            Spacer()

            Button(action: onOpenShare) {
                Image(systemName: "square.and.arrow.up")
                    .font(.subheadline)
                    .foregroundStyle(Color.white)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)

            Button(action: onOpenStudio) {
                Image(systemName: "paintpalette.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color.white)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - 4. Bedside Tiles Theme (Modular OLED StandBy Bento Tiles, Portrait & Landscape)

struct BedsideTilesPlayerView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var audioFX: AudioFXManager
    @ObservedObject var progress: PlaybackProgressStore

    let onClose: () -> Void
    let onOpenStudio: () -> Void

    @State private var nightDim: Bool = false

    private var artworkCandidates: [URL] {
        player.currentArtworkCandidates.isEmpty
            ? (player.currentTrack?.highResArtworkCandidates ?? [])
            : player.currentArtworkCandidates
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 14) {
                    HStack {
                        Button(action: onClose) {
                            Image(systemName: "chevron.down")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color.white.opacity(nightDim ? 0.32 : 0.72))
                                .frame(width: 34, height: 34)
                                .background(Color.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button {
                            Haptics.light()
                            withAnimation(.easeInOut(duration: 0.25)) {
                                nightDim.toggle()
                            }
                        } label: {
                            Label(nightDim ? "Dim On" : "Night Dim", systemImage: nightDim ? "moon.fill" : "moon")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(nightDim ? Color.orange.opacity(0.85) : Color.white.opacity(0.75))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.white.opacity(0.08), in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button(action: onOpenStudio) {
                            Image(systemName: "paintpalette.fill")
                                .font(.subheadline)
                                .foregroundStyle(Color.white.opacity(nightDim ? 0.32 : 0.72))
                                .frame(width: 34, height: 34)
                                .background(Color.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, max(geo.safeAreaInsets.top, isLandscape ? 10 : 44))
                    .padding(.horizontal, 20)

                    if isLandscape {
                        HStack(spacing: 14) {
                            clockTile
                            trackArtTile
                            transportTile
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, max(geo.safeAreaInsets.bottom, 16))
                    } else {
                        VStack(spacing: 14) {
                            clockTile
                            HStack(spacing: 14) {
                                trackArtTile
                                transportTile
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, max(geo.safeAreaInsets.bottom, 24))
                    }
                }
            }
        }
    }

    private var clockTile: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            VStack(alignment: .leading, spacing: 6) {
                Text(context.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()).uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(1.6)
                    .foregroundStyle(nightDim ? Color.orange.opacity(0.55) : Brand.accent)

                Text(context.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(nightDim ? Color.orange.opacity(0.82) : Color.white)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    Circle()
                        .fill(player.isPlaying ? Brand.accent : Color.white.opacity(0.3))
                        .frame(width: 7, height: 7)
                    Text(player.isPlaying ? "Playing" : "Paused")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.white.opacity(nightDim ? 0.35 : 0.65))
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
    }

    private var trackArtTile: some View {
        VStack(alignment: .leading, spacing: 10) {
            ArtworkImageView(candidates: artworkCandidates, size: nil, cornerRadius: 14)
                .aspectRatio(1, contentMode: .fit)
                .opacity(nightDim ? 0.45 : 1.0)

            VStack(alignment: .leading, spacing: 2) {
                Text(player.currentTrack?.title ?? "Not Playing")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.white.opacity(nightDim ? 0.55 : 0.95))
                    .lineLimit(1)
                Text(player.currentTrack?.artist ?? "")
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(nightDim ? 0.35 : 0.6))
                    .lineLimit(1)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var transportTile: some View {
        VStack(spacing: 16) {
            if let codec = player.audioCodecShortLabel {
                Text(codec)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(nightDim ? 0.45 : 0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.45), lineWidth: 0.9)
                    )
            }

            Spacer(minLength: 0)

            Button {
                Haptics.medium()
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(nightDim ? Color.orange.opacity(0.75) : Color.white)
            }
            .buttonStyle(.plain)

            HStack(spacing: 24) {
                Button {
                    Haptics.light()
                    player.previousTrack()
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.title3)
                        .foregroundStyle(Color.white.opacity(nightDim ? 0.4 : 0.82))
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.light()
                    player.nextTrack()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.title3)
                        .foregroundStyle(Color.white.opacity(nightDim ? 0.4 : 0.82))
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 0)

            Text(audioFX.hasActiveEffects ? "DSP Active" : "Direct Output")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(audioFX.hasActiveEffects ? Brand.accent : Color.white.opacity(0.45))
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}
