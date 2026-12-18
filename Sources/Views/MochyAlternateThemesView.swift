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

// MARK: - 5. Horizon Dial Theme (Viral Mochy TikTok Curved Artwork Arc + Radial Tick Dial + Kinetic Lyrics)

struct HorizonDialPlayerView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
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

    private var fraction: Double {
        guard progress.duration > 0 else { return 0 }
        return min(1, max(0, progress.currentTime / progress.duration))
    }

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let isLandscape = W > H

            ZStack {
                // Soft blurred cover atmosphere
                ArtworkImageView(candidates: artworkCandidates, size: nil, cornerRadius: 0)
                    .frame(width: W, height: H)
                    .blur(radius: 44)
                    .overlay(
                        LinearGradient(
                            colors: [Color.black.opacity(0.28), Color.black.opacity(0.76)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .ignoresSafeArea()

                if isLandscape {
                    landscapeHorizon(W: W, H: H, safeTop: geo.safeAreaInsets.top, safeBottom: geo.safeAreaInsets.bottom)
                } else {
                    portraitHorizon(W: W, H: H, safeTop: geo.safeAreaInsets.top, safeBottom: geo.safeAreaInsets.bottom)
                }
            }
            .frame(width: W, height: H)
            .clipped()
        }
    }

    private func portraitHorizon(W: CGFloat, H: CGFloat, safeTop: CGFloat, safeBottom: CGFloat) -> some View {
        let discDiameter = W * 1.48
        let arcBottomY = H * 0.44
        return ZStack(alignment: .top) {
            // Giant curved circular album art horizon sweeping across the top
            ArtworkImageView(candidates: artworkCandidates, size: discDiameter, cornerRadius: discDiameter * 0.5)
                .frame(width: discDiameter, height: discDiameter)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.32), lineWidth: 2.5)
                )
                .shadow(color: Color.black.opacity(0.45), radius: 24, y: 12)
                .position(x: W * 0.5, y: arcBottomY - discDiameter * 0.5)

            // Curved Radial Tick-Mark Dial hugging the bottom arc of the artwork
            radialArcDial(width: W, radius: discDiameter * 0.5 + 16, centerY: arcBottomY - discDiameter * 0.5)
                .frame(width: W, height: arcBottomY + 46)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let ratio = min(1, max(0, value.location.x / max(1, W)))
                            player.seek(to: Double(ratio) * progress.duration)
                        }
                )

            // Top Floating Navigation Bar
            horizonTopBar
                .padding(.top, max(safeTop, 46))
                .padding(.horizontal, 20)

            // Bottom Half: Kinetic Oversized Lyrics + Right Vertical Floating Controls
            VStack(spacing: 0) {
                Spacer()
                    .frame(height: arcBottomY + 34)

                HStack(alignment: .bottom, spacing: 10) {
                    horizonLyricsScroll
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    verticalGlassControls
                        .padding(.bottom, max(safeBottom, 20))
                }
                .padding(.leading, 22)
                .padding(.trailing, 14)

                // Subtle bottom track metadata bar
                HStack(spacing: 8) {
                    Text(player.currentTrack?.title ?? "Not Playing")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.white.opacity(0.85))
                        .lineLimit(1)
                    Text("·")
                        .foregroundStyle(Color.white.opacity(0.45))
                    Text(player.currentTrack?.artist ?? "")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.60))
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 22)
                .padding(.bottom, max(safeBottom, 16))
            }
        }
    }

    private func landscapeHorizon(W: CGFloat, H: CGFloat, safeTop: CGFloat, safeBottom: CGFloat) -> some View {
        let discSize = min(H - 54, W * 0.38)
        return VStack(spacing: 0) {
            horizonTopBar
                .padding(.top, max(safeTop, 10))
                .padding(.horizontal, 24)

            HStack(spacing: 24) {
                VStack(spacing: 14) {
                    ArtworkImageView(candidates: artworkCandidates, size: discSize, cornerRadius: discSize * 0.5)
                        .frame(width: discSize, height: discSize)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.32), lineWidth: 2))
                        .shadow(color: Color.black.opacity(0.45), radius: 18, y: 8)

                    HStack(spacing: 20) {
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
                                .font(.system(size: 44))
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
                }
                .frame(width: W * 0.40)

                horizonLyricsScroll
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, max(safeBottom, 12))
        }
    }

    private func radialArcDial(width: CGFloat, radius: CGFloat, centerY: CGFloat) -> some View {
        Canvas { ctx, size in
            let cx = size.width * 0.5
            let tickCount = 34
            let startDeg = 60.0
            let endDeg = 120.0
            let activeIndex = Int(round(fraction * Double(tickCount)))

            for i in 0...tickCount {
                let t = Double(i) / Double(tickCount)
                let deg = endDeg - t * (endDeg - startDeg)
                let rad = deg * Double.pi / 180.0
                let isMajor = i % 5 == 0
                let innerR = radius + 4
                let outerR = radius + (isMajor ? 24 : 15)

                let p1 = CGPoint(x: cx + CGFloat(cos(rad)) * innerR, y: centerY + CGFloat(sin(rad)) * innerR)
                let p2 = CGPoint(x: cx + CGFloat(cos(rad)) * outerR, y: centerY + CGFloat(sin(rad)) * outerR)

                var path = Path()
                path.move(to: p1)
                path.addLine(to: p2)

                let isPassed = i <= activeIndex
                let color = isPassed ? Color.white.opacity(0.95) : Color.white.opacity(isMajor ? 0.42 : 0.24)
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: isMajor ? 2.6 : 1.8, lineCap: .round))
            }
        }
    }

    private var horizonLyricsScroll: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if let lyrics = player.lyrics, !lyrics.lines.isEmpty {
                        ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { idx, line in
                            horizonLyricLine(idx: idx, line: line)
                                .id(idx)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(player.currentTrack?.title ?? "Not Playing")
                                .font(.system(size: 32, weight: .heavy, design: .rounded))
                                .foregroundStyle(Color.white)
                            Text(player.currentTrack?.artist ?? "")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(Color.white.opacity(0.65))
                        }
                        .padding(.top, 24)
                    }
                }
                .padding(.vertical, 16)
            }
            .onChange(of: lyricState.activeLyricIndex) { active in
                if let active {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.85)) {
                        proxy.scrollTo(active, anchor: .center)
                    }
                }
            }
        }
    }

    private func horizonLyricLine(idx: Int, line: LyricLine) -> some View {
        let isActive = lyricState.activeLyricIndex == idx
        return Button {
            Haptics.light()
            player.seek(to: max(0, line.time - lyricState.lyricsOffset))
        } label: {
            Text(line.text)
                .font(.system(size: isActive ? 32 : 23, weight: isActive ? .heavy : .bold, design: .rounded))
                .foregroundStyle(isActive ? Color.white : Color.white.opacity(0.32))
                .blur(radius: isActive ? 0 : 1.0)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.spring(response: 0.34, dampingFraction: 0.82), value: isActive)
        }
        .buttonStyle(.plain)
    }

    private var verticalGlassControls: some View {
        VStack(spacing: 14) {
            if let track = player.currentTrack {
                Button {
                    Haptics.medium()
                    library.toggleFavorite(track)
                } label: {
                    Image(systemName: library.isFavorite(track) ? "heart.fill" : "heart")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(library.isFavorite(track) ? Brand.accent : Color.white)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.14), in: Circle())
                }
                .buttonStyle(.plain)
            }

            Button {
                Haptics.light()
                player.previousTrack()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color.white)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)

            Button {
                Haptics.medium()
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.body.weight(.bold))
                    .foregroundStyle(Color.black)
                    .frame(width: 44, height: 44)
                    .background(Color.white, in: Circle())
            }
            .buttonStyle(.plain)

            Button {
                Haptics.light()
                player.nextTrack()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color.white)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private var horizonTopBar: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 34, height: 34)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            HStack(spacing: 8) {
                Button(action: onOpenShare) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.subheadline)
                        .foregroundStyle(Color.white)
                        .frame(width: 34, height: 34)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)

                Button(action: onOpenStudio) {
                    Image(systemName: "paintpalette.fill")
                        .font(.subheadline)
                        .foregroundStyle(Color.white)
                        .frame(width: 34, height: 34)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
