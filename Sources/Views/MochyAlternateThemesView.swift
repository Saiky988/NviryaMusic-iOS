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
    @ObservedObject var lyricState: PlaybackActiveLineStore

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
                                        lyricFocusRow(idx: idx, line: line)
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

    private func lyricFocusRow(idx: Int, line: LyricLine) -> some View {
        let isActive = lyricState.activeLyricIndex == idx
        return Button {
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

// MARK: - 4. Bedside Tiles Theme (Bounded Zero-Overflow OLED StandBy Bento Tiles, Portrait & Landscape)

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
            let W = geo.size.width
            let H = geo.size.height
            let isLandscape = W > H
            let padH: CGFloat = isLandscape ? max(geo.safeAreaInsets.leading, geo.safeAreaInsets.trailing, 20) : 18
            let padTop: CGFloat = max(geo.safeAreaInsets.top, isLandscape ? 12 : 48)
            let padBottom: CGFloat = max(geo.safeAreaInsets.bottom, isLandscape ? 14 : 24)
            let contentW = max(200, W - padH * 2)
            let contentH = max(200, H - padTop - padBottom - 54)

            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 12) {
                    bedsideTopBar
                        .frame(height: 38)
                        .padding(.horizontal, padH)
                        .padding(.top, padTop)

                    if isLandscape {
                        let tileW = max(100, (contentW - 24) / 3.0)
                        let artSize = max(72, min(tileW - 28, contentH - 76))
                        HStack(spacing: 12) {
                            clockTile
                                .frame(width: tileW, height: contentH)
                            trackArtTile(artSize: artSize)
                                .frame(width: tileW, height: contentH)
                            transportTile
                                .frame(width: tileW, height: contentH)
                        }
                        .padding(.horizontal, padH)
                        .padding(.bottom, padBottom)
                    } else {
                        let topH = contentH * 0.40
                        let bottomH = contentH * 0.60 - 12
                        let halfW = max(100, (contentW - 12) / 2.0)
                        let artSize = max(76, min(halfW - 28, bottomH - 78))
                        VStack(spacing: 12) {
                            clockTile
                                .frame(width: contentW, height: topH)
                            HStack(spacing: 12) {
                                trackArtTile(artSize: artSize)
                                    .frame(width: halfW, height: bottomH)
                                transportTile
                                    .frame(width: halfW, height: bottomH)
                            }
                        }
                        .padding(.horizontal, padH)
                        .padding(.bottom, padBottom)
                    }
                }
            }
            .frame(width: W, height: H)
            .clipped()
        }
    }

    private var bedsideTopBar: some View {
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
    }

    private var clockTile: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            VStack(alignment: .leading, spacing: 6) {
                Text(context.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()).uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(1.6)
                    .foregroundStyle(nightDim ? Color.orange.opacity(0.55) : Brand.accent)

                Text(context.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(nightDim ? Color.orange.opacity(0.82) : Color.white)
                    .minimumScaleFactor(0.55)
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
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
            )
            .clipped()
        }
    }

    private func trackArtTile(artSize: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ArtworkImageView(candidates: artworkCandidates, size: artSize, cornerRadius: 14)
                .frame(width: artSize, height: artSize)
                .clipped()
                .opacity(nightDim ? 0.45 : 1.0)

            Spacer(minLength: 0)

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
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
        .clipped()
    }

    private var transportTile: some View {
        VStack(spacing: 14) {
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
                    .font(.system(size: 52))
                    .foregroundStyle(nightDim ? Color.orange.opacity(0.75) : Color.white)
            }
            .buttonStyle(.plain)

            HStack(spacing: 22) {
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
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
        .clipped()
    }
}

// MARK: - 5. Cover Ring Theme (1:1 Mochy CoverRing.kt — Curved Cover Arc + Live 28-Bar Beat Visualizer + Expandable Seek Arc + Kinetic Lyrics)

struct HorizonDialPlayerView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var theme: PlayerThemeStore
    @ObservedObject var progress: PlaybackProgressStore
    @ObservedObject var lyricState: PlaybackActiveLineStore

    let onClose: () -> Void
    let onOpenStudio: () -> Void
    let onOpenShare: () -> Void

    @State private var ringExpanded: CGFloat = 0
    @State private var isScrubbingArc: Bool = false
    @State private var dragFraction: Double = 0

    private var artworkCandidates: [URL] {
        player.currentArtworkCandidates.isEmpty
            ? (player.currentTrack?.highResArtworkCandidates ?? [])
            : player.currentArtworkCandidates
    }

    private var activeFraction: Double {
        if isScrubbingArc { return dragFraction }
        guard progress.duration > 0 else { return 0 }
        return min(1, max(0, progress.currentTime / progress.duration))
    }

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let isLandscape = W > H

            ZStack {
                // Solid opaque black base guarantees zero bleed-through from Home
                Color.black.ignoresSafeArea()

                // Soft blurred cover atmosphere
                ArtworkImageView(candidates: artworkCandidates, size: nil, cornerRadius: 0)
                    .frame(width: W, height: H)
                    .blur(radius: 48)
                    .saturation(1.1)
                    .overlay(
                        LinearGradient(
                            colors: [Color.black.opacity(0.24), Color.black.opacity(0.76), Color.black.opacity(0.92)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .clipped()

                if isLandscape {
                    landscapeCoverRingLayout(W: W, H: H, safeTop: geo.safeAreaInsets.top, safeBottom: geo.safeAreaInsets.bottom)
                } else {
                    portraitCoverRingLayout(W: W, H: H, safeTop: geo.safeAreaInsets.top, safeBottom: geo.safeAreaInsets.bottom)
                }
            }
            .frame(width: W, height: H)
            .clipped()
        }
    }

    private func portraitCoverRingLayout(W: CGFloat, H: CGFloat, safeTop: CGFloat, safeBottom: CGFloat) -> some View {
        let circleDiameter = W * 1.62
        let circleRadius = circleDiameter * 0.5
        let circleCenterY = H * 0.43 - circleRadius
        let arcBottomY = circleCenterY + circleRadius

        return ZStack(alignment: .top) {
            // 1. Giant circular upper cover clipped cleanly to the top horizon
            ArtworkImageView(candidates: artworkCandidates, size: circleDiameter, cornerRadius: circleRadius)
                .frame(width: circleDiameter, height: circleDiameter)
                .clipShape(Circle())
                .shadow(color: Color.black.opacity(0.45), radius: 24, y: 12)
                .position(x: W * 0.5, y: circleCenterY)
                .allowsHitTesting(false)

            // 2. Mochy CoverRing: Live 28-Bar Beat Visualizer radiating outward + Expandable Curved Seek Arc
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !player.isPlaying && !isScrubbingArc)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let pulse = Double(player.beatPulse)
                let expVal = ringExpanded
                let frac = activeFraction

                Canvas { context, size in
                    let center = CGPoint(x: size.width * 0.5, y: circleCenterY)

                    // A. Live Beat Visualizer Bars (Mochy CoverRing.kt drawBars math)
                    if theme.beatVisualizerEnabled {
                        let barCount = 26
                        let startDeg: Double = 128
                        let endDeg: Double = 52
                        let gap: CGFloat = 13 + 28 * expVal
                        let minLen: CGFloat = 4
                        let maxLen: CGFloat = 46
                        let barAlpha = 0.58 * (1.0 - 0.42 * Double(expVal))

                        for i in 0..<barCount {
                            let u = Double(i) / Double(barCount - 1)
                            let deg = startDeg + (endDeg - startDeg) * u
                            let rad = deg * .pi / 180.0
                            let dx = CGFloat(cos(rad))
                            let dy = CGFloat(sin(rad))

                            let level: Double
                            if player.isPlaying {
                                // Smooth multi-band reactive beat curve synced to playback pulse & time
                                let bassWeight = 1.0 - abs(u - 0.35) * 0.85
                                let w1 = 0.5 + 0.5 * sin(t * 7.2 + u * 9.5)
                                let w2 = 0.5 + 0.5 * cos(t * 11.4 - u * 14.0)
                                let w3 = 0.5 + 0.5 * sin(t * 4.1 + u * 5.2)
                                let raw = (w1 * 0.44 + w2 * 0.32 + w3 * 0.24) * max(0.35, bassWeight)
                                let boosted = min(1.0, raw * (0.62 + pulse * 0.65))
                                level = boosted * boosted * (3.0 - 2.0 * boosted)
                            } else {
                                level = 0.04
                            }

                            // Taper slightly on the far left over the lyrics start
                            let taper = 0.68 + 0.32 * min(u, 0.30) / 0.30
                            let length = minLen + (maxLen - minLen) * CGFloat(level * taper)
                            let p1 = CGPoint(x: center.x + dx * (circleRadius + gap), y: center.y + dy * (circleRadius + gap))
                            let p2 = CGPoint(x: center.x + dx * (circleRadius + gap + length), y: center.y + dy * (circleRadius + gap + length))

                            var barPath = Path()
                            barPath.move(to: p1)
                            barPath.addLine(to: p2)
                            context.stroke(
                                barPath,
                                with: .color(Color.white.opacity(barAlpha)),
                                style: StrokeStyle(lineWidth: 5.0, lineCap: .round)
                            )
                        }
                    }

                    // B. Expandable Curved Seek Arc along the cover rim (Mochy CoverRing.kt drawSeekArc)
                    let barR = circleRadius + (-12 + 30 * expVal)
                    let arcStartDeg: Double = 124
                    let arcEndDeg: Double = 56
                    let ink = 0.34 + 0.66 * Double(expVal)
                    let strokeW: CGFloat = 3.0 + 3.5 * expVal

                    var trackArc = Path()
                    trackArc.addArc(
                        center: center,
                        radius: barR,
                        startAngle: .degrees(arcEndDeg),
                        endAngle: .degrees(arcStartDeg),
                        clockwise: false
                    )
                    context.stroke(
                        trackArc,
                        with: .color(Color.white.opacity(0.34 * ink)),
                        style: StrokeStyle(lineWidth: strokeW, lineCap: .round)
                    )

                    let activeEndDeg = arcStartDeg + (arcEndDeg - arcStartDeg) * max(0.01, frac)
                    var activeArc = Path()
                    activeArc.addArc(
                        center: center,
                        radius: barR,
                        startAngle: .degrees(activeEndDeg),
                        endAngle: .degrees(arcStartDeg),
                        clockwise: false
                    )
                    context.stroke(
                        activeArc,
                        with: .color(Color.white.opacity(0.96 * ink)),
                        style: StrokeStyle(lineWidth: strokeW, lineCap: .round)
                    )
                }
            }
            .frame(width: W, height: H)
            .allowsHitTesting(false)

            // Invisible touch band along the curved rim to scrub playback smoothly
            Color.clear
                .frame(width: W, height: 84)
                .contentShape(Rectangle())
                .position(x: W * 0.5, y: arcBottomY + 10)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { val in
                            if !isScrubbingArc {
                                Haptics.light()
                                isScrubbingArc = true
                                withAnimation(.spring(response: 0.30, dampingFraction: 0.72)) {
                                    ringExpanded = 1.0
                                }
                            }
                            let frac = max(0, min(1, Double((val.location.x - 24) / max(1, W - 48))))
                            dragFraction = frac
                        }
                        .onEnded { val in
                            let frac = max(0, min(1, Double((val.location.x - 24) / max(1, W - 48))))
                            if progress.duration > 0 {
                                player.seek(to: frac * progress.duration)
                            }
                            isScrubbingArc = false
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
                                ringExpanded = 0.0
                            }
                        }
                )

            // 3. Lower Kinetic Synced Lyrics + Right-Edge Vertical Controls
            VStack(spacing: 0) {
                Spacer()
                    .frame(height: arcBottomY + 58 + ringExpanded * 18)

                HStack(alignment: .bottom, spacing: 8) {
                    kineticLyricsColumn
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()

                    verticalGlassControls
                        .padding(.bottom, 10)
                }
                .padding(.leading, 22)
                .padding(.trailing, 14)

                // Compact bottom track metadata strip
                if let track = player.currentTrack {
                    HStack(spacing: 8) {
                        Text(track.title)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.white.opacity(0.88))
                            .lineLimit(1)
                        Text("·")
                            .foregroundStyle(Color.white.opacity(0.42))
                        Text(track.artist)
                            .font(.caption)
                            .foregroundStyle(Color.white.opacity(0.60))
                            .lineLimit(1)
                        Spacer()
                        if isScrubbingArc && progress.duration > 0 {
                            Text(Track.formatTime(dragFraction * progress.duration))
                                .font(.caption.monospacedDigit().weight(.bold))
                                .foregroundStyle(Color.white)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 6)
                    .padding(.bottom, max(safeBottom, 16) + 4)
                }
            }

            // 4. Floating Top Bar (Dismiss, Share, Studio)
            HStack {
                Button {
                    Haptics.light()
                    onClose()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 36, height: 36)
                        .background(Color.black.opacity(0.40), in: Circle())
                }
                .buttonStyle(.plain)

                Spacer()

                HStack(spacing: 10) {
                    Button {
                        Haptics.light()
                        onOpenShare()
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline)
                            .foregroundStyle(Color.white)
                            .frame(width: 36, height: 36)
                            .background(Color.black.opacity(0.40), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        Haptics.light()
                        onOpenStudio()
                    } label: {
                        Image(systemName: "paintpalette.fill")
                            .font(.subheadline)
                            .foregroundStyle(Color.white)
                            .frame(width: 36, height: 36)
                            .background(Color.black.opacity(0.40), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, max(safeTop, 48) + 4)
        }
    }

    private func landscapeCoverRingLayout(W: CGFloat, H: CGFloat, safeTop: CGFloat, safeBottom: CGFloat) -> some View {
        let artSide = min(H - 96, W * 0.30, 210)
        return VStack(spacing: 10) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "chevron.down")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.14), in: Circle())
                }
                .buttonStyle(.plain)
                Spacer()
                Button(action: onOpenStudio) {
                    Image(systemName: "paintpalette.fill")
                        .font(.subheadline)
                        .foregroundStyle(Color.white)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.14), in: Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, max(safeTop, 8))

            HStack(spacing: 24) {
                VStack(spacing: 12) {
                    ArtworkImageView(candidates: artworkCandidates, size: artSide, cornerRadius: artSide * 0.5)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.24), lineWidth: 2))
                        .shadow(color: Color.black.opacity(0.45), radius: 18, y: 8)

                    if let track = player.currentTrack {
                        Text(track.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                    }

                    HStack(spacing: 26) {
                        Button { Haptics.light(); player.previousTrack() } label: {
                            Image(systemName: "backward.fill").font(.title3).foregroundStyle(Color.white)
                        }.buttonStyle(.plain)
                        Button { Haptics.medium(); player.togglePlayPause() } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.title2.weight(.bold)).foregroundStyle(Color.black)
                                .frame(width: 48, height: 48).background(Color.white, in: Circle())
                        }.buttonStyle(.plain)
                        Button { Haptics.light(); player.nextTrack() } label: {
                            Image(systemName: "forward.fill").font(.title3).foregroundStyle(Color.white)
                        }.buttonStyle(.plain)
                    }
                }
                .frame(width: W * 0.38)

                kineticLyricsColumn
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, max(safeBottom, 12))
        }
    }

    private var kineticLyricsColumn: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                if let lyrics = player.lyrics, !lyrics.lines.isEmpty {
                    LazyVStack(alignment: theme.lyricsCentered ? .center : .leading, spacing: 18) {
                        Color.clear.frame(height: 10)
                        ForEach(Array(lyrics.lines.enumerated()), id: \.offset) { idx, line in
                            let isActive = idx == lyricState.activeLineIndex
                            let dist = abs(idx - (lyricState.activeLineIndex ?? 0))
                            let baseSize: CGFloat = (isActive ? 29 : 22) * CGFloat(theme.lyricsFontScale)
                            let blurAmt: CGFloat = {
                                if isActive { return 0 }
                                switch theme.lyricsStyle {
                                case .fadeMinimal, .metroBold: return 0
                                default: return min(3.4, CGFloat(dist) * 1.15)
                                }
                            }()

                            Button {
                                Haptics.light()
                                if let t = line.startTime {
                                    player.seek(to: max(0, t - lyricState.lyricsOffset))
                                }
                            } label: {
                                Text(line.text)
                                    .font(.system(size: baseSize, weight: isActive ? .heavy : .bold, design: .rounded))
                                    .foregroundStyle(isActive ? Color.white : Color.white.opacity(dist == 1 ? 0.44 : 0.24))
                                    .multilineTextAlignment(theme.lyricsCentered ? .center : .leading)
                                    .blur(radius: blurAmt)
                                    .scaleEffect(isActive ? 1.0 : 0.96, anchor: theme.lyricsCentered ? .center : .leading)
                                    .frame(maxWidth: .infinity, alignment: theme.lyricsCentered ? .center : .leading)
                                    .animation(.spring(response: 0.36, dampingFraction: 0.82), value: isActive)
                            }
                            .buttonStyle(.plain)
                            .id(idx)
                        }
                        Color.clear.frame(height: 110)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(player.currentTrack?.title ?? "Not Playing")
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color.white)
                        Text(player.currentTrack?.artist ?? "")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.62))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 24)
                }
            }
            .onChange(of: lyricState.activeLineIndex) { newIndex in
                if let idx = newIndex {
                    withAnimation(.spring(response: 0.48, dampingFraction: 0.84)) {
                        proxy.scrollTo(idx, anchor: .center)
                    }
                }
            }
        }
    }

    private var verticalGlassControls: some View {
        let isFav = player.currentTrack.map { library.isFavorite($0) } ?? false
        return VStack(spacing: 12) {
            Button {
                if let tr = player.currentTrack {
                    Haptics.light()
                    library.toggleFavorite(tr)
                }
            } label: {
                Image(systemName: isFav ? "heart.fill" : "heart")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(isFav ? Color.pink : Color.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)

            Button {
                Haptics.light()
                player.previousTrack()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)

            Button {
                Haptics.medium()
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.black)
                    .frame(width: 50, height: 50)
                    .background(Color.white, in: Circle())
            }
            .buttonStyle(.plain)

            Button {
                Haptics.light()
                player.nextTrack()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - 6. Dedicated Turntable Theme (Mochy PlayerStyle.TURNTABLE)

struct TurntablePlayerView: View {
    @EnvironmentObject private var player: AudioPlayerManager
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
            let W = geo.size.width
            let H = geo.size.height
            let isLandscape = W > H
            let padTop = max(geo.safeAreaInsets.top, isLandscape ? 10 : 48)
            let padBottom = max(geo.safeAreaInsets.bottom, isLandscape ? 14 : 28)

            ZStack {
                Color.black.ignoresSafeArea()

                ArtworkImageView(candidates: artworkCandidates, size: nil, cornerRadius: 0)
                    .frame(width: W, height: H)
                    .blur(radius: 56)
                    .overlay(Color.black.opacity(0.68))
                    .clipped()

                VStack(spacing: isLandscape ? 10 : 18) {
                    HStack {
                        Button(action: onClose) {
                            Image(systemName: "chevron.down")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color.white)
                                .frame(width: 36, height: 36)
                                .background(Color.white.opacity(0.14), in: Circle())
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        HStack(spacing: 10) {
                            Button(action: onOpenFX) {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.white)
                                    .frame(width: 36, height: 36)
                                    .background(Color.white.opacity(0.14), in: Circle())
                            }
                            .buttonStyle(.plain)

                            Button(action: onOpenStudio) {
                                Image(systemName: "paintpalette.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.white)
                                    .frame(width: 36, height: 36)
                                    .background(Color.white.opacity(0.14), in: Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, padTop)

                    if isLandscape {
                        HStack(spacing: 28) {
                            TurntableVinylView(
                                candidates: artworkCandidates,
                                size: min(H - padTop - padBottom - 54, 240),
                                isPlaying: player.isPlaying,
                                showTonearm: true
                            )
                            turntableInfoControls
                                .frame(maxWidth: .infinity)
                        }
                        .padding(.horizontal, 26)
                        .padding(.bottom, padBottom)
                    } else {
                        Spacer(minLength: 4)
                        TurntableVinylView(
                            candidates: artworkCandidates,
                            size: min(W - 56, 310),
                            isPlaying: player.isPlaying,
                            showTonearm: true
                        )
                        Spacer(minLength: 10)
                        turntableInfoControls
                            .padding(.horizontal, 26)
                            .padding(.bottom, padBottom)
                    }
                }
            }
            .frame(width: W, height: H)
            .clipped()
        }
    }

    private var turntableInfoControls: some View {
        VStack(spacing: 16) {
            if let track = player.currentTrack {
                VStack(spacing: 4) {
                    Text(track.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.68))
                        .lineLimit(1)
                }
            }

            WavySeekBarView(
                progress: progress,
                style: .wavy,
                isPlaying: player.isPlaying,
                onSeek: { player.seek(to: $0) }
            )

            HStack(spacing: 44) {
                Button { Haptics.light(); player.previousTrack() } label: {
                    Image(systemName: "backward.fill").font(.title2).foregroundStyle(Color.white)
                }.buttonStyle(.plain)

                Button { Haptics.medium(); player.togglePlayPause() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title.weight(.bold))
                        .foregroundStyle(Color.black)
                        .frame(width: 64, height: 64)
                        .background(Color.white, in: Circle())
                }.buttonStyle(.plain)

                Button { Haptics.light(); player.nextTrack() } label: {
                    Image(systemName: "forward.fill").font(.title2).foregroundStyle(Color.white)
                }.buttonStyle(.plain)
            }
        }
    }
}
