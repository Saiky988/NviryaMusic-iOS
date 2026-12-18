import SwiftUI
import UIKit

// MARK: - 1. Spinning Vinyl & Articulated Turntable View

struct TurntableVinylView: View {
    let candidates: [URL]
    let size: CGFloat
    let isPlaying: Bool
    let showTonearm: Bool

    @State private var angle: Double = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isPlaying)) { context in
            let spinAngle = isPlaying
                ? (context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 9.0) / 9.0) * 360.0
                : angle

            ZStack(alignment: .topTrailing) {
                ZStack {
                    // Outer vinyl platter shadow & rim
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(white: 0.14),
                                    Color(white: 0.05),
                                    Color(white: 0.11),
                                    Color(white: 0.03)
                                ],
                                center: .center,
                                startRadius: size * 0.18,
                                endRadius: size * 0.50
                            )
                        )
                        .frame(width: size, height: size)
                        .shadow(color: Color.black.opacity(0.55), radius: 22, y: 12)

                    // Subtle concentric vinyl grooves
                    ForEach([0.46, 0.41, 0.36, 0.31], id: \.self) { ratio in
                        Circle()
                            .strokeBorder(Color.white.opacity(0.06), lineWidth: 0.7)
                            .frame(width: size * ratio * 2, height: size * ratio * 2)
                    }

                    // Glossy diagonal light sheen
                    Circle()
                        .fill(
                            AngularGradient(
                                colors: [
                                    Color.white.opacity(0.0),
                                    Color.white.opacity(0.14),
                                    Color.white.opacity(0.0),
                                    Color.white.opacity(0.0),
                                    Color.white.opacity(0.10),
                                    Color.white.opacity(0.0)
                                ],
                                center: .center
                            )
                        )
                        .frame(width: size * 0.96, height: size * 0.96)
                        .allowsHitTesting(false)

                    // Center album art label
                    ArtworkImageView(
                        candidates: candidates,
                        size: size * 0.48,
                        cornerRadius: size * 0.24
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Color.black.opacity(0.45), lineWidth: 2)
                    )

                    // Spindle hole
                    Circle()
                        .fill(Color(white: 0.08))
                        .frame(width: size * 0.055, height: size * 0.055)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                        )
                }
                .rotationEffect(.degrees(spinAngle))
                .onChange(of: isPlaying) { playing in
                    if !playing {
                        angle = spinAngle
                    }
                }

                // Articulated metallic tonearm (swings onto groove when playing, lifts when paused)
                if showTonearm {
                    TonearmView(isEngaged: isPlaying, scale: size / 270.0)
                        .offset(x: size * 0.06, y: -size * 0.04)
                }
            }
            .frame(width: size, height: size)
        }
    }
}

private struct TonearmView: View {
    let isEngaged: Bool
    let scale: CGFloat

    var body: some View {
        ZStack(alignment: .top) {
            // Pivot base
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(white: 0.72), Color(white: 0.28)],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: 20 * scale
                    )
                )
                .frame(width: 34 * scale, height: 34 * scale)
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.45), radius: 6, y: 3)

            // Metallic arm + cartridge head
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2.5 * scale)
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.85), Color(white: 0.45)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 5 * scale, height: 118 * scale)

                RoundedRectangle(cornerRadius: 3 * scale)
                    .fill(Color(white: 0.18))
                    .frame(width: 14 * scale, height: 22 * scale)
                    .overlay(
                        RoundedRectangle(cornerRadius: 3 * scale)
                            .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8)
                    )
                    .rotationEffect(.degrees(18))
                    .offset(x: -3 * scale, y: -4 * scale)
            }
            .offset(y: 16 * scale)
            .rotationEffect(
                .degrees(isEngaged ? 26 : 4),
                anchor: .top
            )
            .animation(.spring(response: 0.55, dampingFraction: 0.78), value: isEngaged)
        }
    }
}

// MARK: - 2. Animated Wavy / Plain Seekbar (Mochy / M3 Expressive Style)

struct WavySeekBarView: View {
    @ObservedObject var progress: PlaybackProgressStore
    let style: SeekBarVisualStyle
    let isPlaying: Bool
    let onSeek: (TimeInterval) -> Void

    @State private var isDragging: Bool = false
    @State private var dragFraction: Double = 0

    private var activeFraction: Double {
        if isDragging { return dragFraction }
        guard progress.duration > 0 else { return 0 }
        return min(1, max(0, progress.currentTime / progress.duration))
    }

    private var displayedTime: TimeInterval {
        isDragging ? dragFraction * progress.duration : progress.currentTime
    }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let h = geo.size.height

                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isPlaying || style != .wavy)) { context in
                    let phase = context.date.timeIntervalSinceReferenceDate * 4.5
                    let frac = activeFraction
                    let splitX = w * CGFloat(frac)

                    Canvas { ctx, size in
                        let midY = size.height * 0.5

                        // Inactive track
                        var inactivePath = Path()
                        inactivePath.move(to: CGPoint(x: splitX, y: midY))
                        inactivePath.addLine(to: CGPoint(x: size.width, y: midY))
                        ctx.stroke(
                            inactivePath,
                            with: .color(Color.white.opacity(0.24)),
                            style: StrokeStyle(lineWidth: style == .plain ? 2.5 : 3.5, lineCap: .round)
                        )

                        // Active track (Wavy sine curve when .wavy & playing, crisp straight line otherwise)
                        var activePath = Path()
                        if style == .wavy && isPlaying && splitX > 4 {
                            let waveAmp: CGFloat = isDragging ? 4.2 : 3.2
                            let waveLen: CGFloat = 20.0
                            let steps = max(2, Int(splitX / 2.5))
                            for i in 0...steps {
                                let x = min(splitX, CGFloat(i) * (splitX / CGFloat(steps)))
                                let fadeEdge = min(1.0, min(x / 10.0, (splitX - x) / 10.0))
                                let y = midY + sin((x / waveLen) * .pi * 2.0 - CGFloat(phase)) * waveAmp * max(0, fadeEdge)
                                if i == 0 {
                                    activePath.move(to: CGPoint(x: x, y: y))
                                } else {
                                    activePath.addLine(to: CGPoint(x: x, y: y))
                                }
                            }
                        } else {
                            activePath.move(to: CGPoint(x: 0, y: midY))
                            activePath.addLine(to: CGPoint(x: splitX, y: midY))
                        }

                        ctx.stroke(
                            activePath,
                            with: .color(Color.white.opacity(0.95)),
                            style: StrokeStyle(lineWidth: isDragging ? 4.5 : (style == .plain ? 2.8 : 3.6), lineCap: .round, lineJoin: .round)
                        )

                        // Thumb knob
                        let thumbR: CGFloat = isDragging ? 7.5 : (style == .plain ? 5.5 : 6.0)
                        let thumbRect = CGRect(x: splitX - thumbR, y: midY - thumbR, width: thumbR * 2, height: thumbR * 2)
                        ctx.fill(Path(ellipseIn: thumbRect), with: .color(Color.white))
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !isDragging {
                                Haptics.light()
                                isDragging = true
                            }
                            dragFraction = min(1, max(0, Double(value.location.x / w)))
                        }
                        .onEnded { value in
                            let finalFrac = min(1, max(0, Double(value.location.x / w)))
                            isDragging = false
                            if progress.duration > 0 {
                                onSeek(finalFrac * progress.duration)
                            }
                        }
                )
                .frame(height: h)
            }
            .frame(height: 22)

            HStack {
                Text(formatTime(displayedTime))
                    .font(.caption2.monospacedDigit().weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.68))
                Spacer()
                Text("-\(formatTime(max(0, progress.duration - displayedTime)))")
                    .font(.caption2.monospacedDigit().weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.68))
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

// MARK: - 3. Interactive iPod Classic Player Theme (1:1 Mochy-Inspired Native iOS)

struct IpodClassicPlayerView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var theme: PlayerThemeStore
    @ObservedObject var progress: PlaybackProgressStore

    let onClose: () -> Void
    let onOpenStudio: () -> Void
    let onOpenFX: () -> Void

    @State private var screenPage: Int = 0 // 0 = Now Playing, 1 = Lyrics, 2 = Up Next
    @State private var lastWheelAngle: Double?
    @State private var wheelAccumulator: Double = 0

    private struct Palette {
        let bodyTop: Color
        let bodyBottom: Color
        let bezel: Color
        let wheelFace: Color
        let wheelEdge: Color
        let wheelInk: Color
        let centerButton: Color
        let screenBg: Color
        let screenInk: Color
        let screenSoftInk: Color
        let headerBg: Color
        let accent: Color
    }

    private var palette: Palette {
        switch theme.ipodFinish {
        case .silver:
            return Palette(
                bodyTop: Color(red: 0.90, green: 0.91, blue: 0.93),
                bodyBottom: Color(red: 0.74, green: 0.76, blue: 0.79),
                bezel: Color(white: 0.14),
                wheelFace: Color(white: 0.97),
                wheelEdge: Color(white: 0.78),
                wheelInk: Color(white: 0.42),
                centerButton: Color(white: 0.86),
                screenBg: Color(white: 0.98),
                screenInk: Color(white: 0.10),
                screenSoftInk: Color(white: 0.44),
                headerBg: Color(red: 0.88, green: 0.90, blue: 0.93),
                accent: Brand.accent
            )
        case .black:
            return Palette(
                bodyTop: Color(red: 0.18, green: 0.19, blue: 0.21),
                bodyBottom: Color(red: 0.08, green: 0.08, blue: 0.09),
                bezel: Color.black,
                wheelFace: Color(red: 0.16, green: 0.16, blue: 0.18),
                wheelEdge: Color(white: 0.26),
                wheelInk: Color(white: 0.86),
                centerButton: Color(red: 0.11, green: 0.11, blue: 0.12),
                screenBg: Color(white: 0.98),
                screenInk: Color(white: 0.10),
                screenSoftInk: Color(white: 0.44),
                headerBg: Color(red: 0.88, green: 0.90, blue: 0.93),
                accent: Brand.accent
            )
        case .u2:
            return Palette(
                bodyTop: Color(red: 0.14, green: 0.14, blue: 0.15),
                bodyBottom: Color(red: 0.06, green: 0.06, blue: 0.07),
                bezel: Color.black,
                wheelFace: Color(red: 0.78, green: 0.12, blue: 0.14),
                wheelEdge: Color(red: 0.56, green: 0.08, blue: 0.10),
                wheelInk: Color.white,
                centerButton: Color(red: 0.10, green: 0.10, blue: 0.11),
                screenBg: Color(white: 0.98),
                screenInk: Color(white: 0.10),
                screenSoftInk: Color(white: 0.44),
                headerBg: Color(red: 0.88, green: 0.90, blue: 0.93),
                accent: Color(red: 0.78, green: 0.12, blue: 0.14)
            )
        case .trueDark:
            return Palette(
                bodyTop: Color(white: 0.07),
                bodyBottom: Color.black,
                bezel: Color(white: 0.12),
                wheelFace: Color(white: 0.12),
                wheelEdge: Color(white: 0.20),
                wheelInk: Color(white: 0.82),
                centerButton: Color(white: 0.07),
                screenBg: Color(white: 0.06),
                screenInk: Color.white,
                screenSoftInk: Color(white: 0.62),
                headerBg: Color(white: 0.12),
                accent: Brand.accent
            )
        }
    }

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let isLandscape = W > H
            let padH: CGFloat = isLandscape ? max(geo.safeAreaInsets.leading, geo.safeAreaInsets.trailing, 24) : 22
            let padTop: CGFloat = max(geo.safeAreaInsets.top, isLandscape ? 10 : 52)
            let padBottom: CGFloat = max(geo.safeAreaInsets.bottom, isLandscape ? 14 : 28)

            ZStack {
                LinearGradient(
                    colors: [palette.bodyTop, palette.bodyBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: isLandscape ? 12 : 22) {
                    // Top bar: dismiss + Studio & FX quick triggers
                    HStack {
                        Button {
                            Haptics.light()
                            onClose()
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(theme.ipodFinish == .silver ? Color.black.opacity(0.65) : Color.white.opacity(0.8))
                                .frame(width: 34, height: 34)
                                .background(Color.black.opacity(theme.ipodFinish == .silver ? 0.08 : 0.30), in: Circle())
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Text("iPod Classic")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.ipodFinish == .silver ? Color.black.opacity(0.55) : Color.white.opacity(0.65))

                        Spacer()

                        HStack(spacing: 8) {
                            Button {
                                Haptics.light()
                                onOpenFX()
                            } label: {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(theme.ipodFinish == .silver ? Color.black.opacity(0.65) : Color.white.opacity(0.85))
                                    .frame(width: 34, height: 34)
                                    .background(Color.black.opacity(theme.ipodFinish == .silver ? 0.08 : 0.30), in: Circle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                Haptics.light()
                                onOpenStudio()
                            } label: {
                                Image(systemName: "paintpalette.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(theme.ipodFinish == .silver ? Color.black.opacity(0.65) : Color.white.opacity(0.85))
                                    .frame(width: 34, height: 34)
                                    .background(Color.black.opacity(theme.ipodFinish == .silver ? 0.08 : 0.30), in: Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, padH)
                    .padding(.top, padTop)

                    if isLandscape {
                        HStack(spacing: 24) {
                            lcdScreen
                                .frame(maxWidth: .infinity)
                            clickWheelView(wheelSize: min(H - padTop - padBottom - 56, 224))
                        }
                        .padding(.horizontal, padH)
                        .padding(.bottom, padBottom)
                    } else {
                        // Recessed LCD Display
                        lcdScreen
                            .padding(.horizontal, padH)

                        Spacer(minLength: 4)

                        // Iconic Tactile Click Wheel
                        clickWheelView(wheelSize: min(W - 80, 250))
                            .padding(.bottom, padBottom)
                    }
                }
            }
            .frame(width: W, height: H)
            .clipped()
        }
    }

    private var lcdScreen: some View {
        VStack(spacing: 0) {
            // Classic LCD Header Bar
            HStack(spacing: 8) {
                Image(systemName: player.isPlaying ? "play.fill" : "pause.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(palette.accent)

                Text(screenPage == 0 ? "Now Playing" : (screenPage == 1 ? "Lyrics" : "Up Next"))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(palette.screenInk)

                Spacer()

                if let codec = player.audioCodecShortLabel {
                    Text(codec)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.screenSoftInk)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(palette.screenSoftInk.opacity(0.5), lineWidth: 0.7)
                        )
                }

                Image(systemName: "battery.100")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.green)
            }
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(palette.headerBg)

            Divider()

            // LCD Content Area
            Group {
                if screenPage == 0 {
                    lcdNowPlayingBody
                } else if screenPage == 1 {
                    lcdLyricsBody
                } else {
                    lcdQueueBody
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.screenBg)
        }
        .frame(height: 245)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.bezel, lineWidth: 3)
        )
        .shadow(color: Color.black.opacity(0.28), radius: 10, y: 4)
    }

    @ViewBuilder
    private var lcdNowPlayingBody: some View {
        if let track = player.currentTrack {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    ArtworkImageView(
                        candidates: player.currentArtworkCandidates.isEmpty ? track.highResArtworkCandidates : player.currentArtworkCandidates,
                        size: 112,
                        cornerRadius: 6
                    )
                    .shadow(color: Color.black.opacity(0.22), radius: 6, y: 3)

                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(max(1, player.currentIndex + 1)) of \(max(1, player.queue.count))")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(palette.screenSoftInk)

                        Text(track.title)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(palette.screenInk)
                            .lineLimit(2)

                        Text(track.artist)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.screenSoftInk)
                            .lineLimit(2)

                        if let album = track.album, !album.isEmpty {
                            Text(album)
                                .font(.system(size: 11))
                                .foregroundStyle(palette.screenSoftInk.opacity(0.8))
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)

                // Classic Glossy Scrubber Bar
                VStack(spacing: 5) {
                    GeometryReader { geo in
                        let frac = progress.duration > 0 ? min(1, max(0, progress.currentTime / progress.duration)) : 0
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(palette.screenSoftInk.opacity(0.20))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [palette.accent.opacity(0.75), palette.accent],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(width: max(6, geo.size.width * CGFloat(frac)))
                        }
                    }
                    .frame(height: 10)

                    HStack {
                        Text(formatClock(progress.currentTime))
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(palette.screenSoftInk)
                        Spacer()
                        Text("-\(formatClock(max(0, progress.duration - progress.currentTime)))")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(palette.screenSoftInk)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
        }
    }

    private var lcdLyricsBody: some View {
        ScrollView {
            if let lyrics = player.lyrics, !lyrics.lines.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(lyrics.lines.prefix(24)) { line in
                        Text(line.text)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.screenInk)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
            } else {
                Text("No lyrics available")
                    .font(.caption)
                    .foregroundStyle(palette.screenSoftInk)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 70)
            }
        }
    }

    private var lcdQueueBody: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(player.queue.enumerated()), id: \.element.id) { idx, item in
                    let isCurrent = idx == player.currentIndex
                    Button {
                        Haptics.light()
                        player.playQueueIndex(idx)
                    } label: {
                        HStack(spacing: 8) {
                            Text(item.title)
                                .font(.system(size: 13, weight: isCurrent ? .bold : .medium))
                                .foregroundStyle(isCurrent ? Color.white : palette.screenInk)
                                .lineLimit(1)
                            Spacer()
                            Text(item.artist)
                                .font(.system(size: 11))
                                .foregroundStyle(isCurrent ? Color.white.opacity(0.85) : palette.screenSoftInk)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(isCurrent ? palette.accent : Color.clear)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func clickWheelView(wheelSize: CGFloat) -> some View {
        let centerSize: CGFloat = wheelSize * 0.344

        return ZStack {
            Circle()
                .fill(palette.wheelFace)
                .frame(width: wheelSize, height: wheelSize)
                .overlay(
                    Circle()
                        .strokeBorder(palette.wheelEdge, lineWidth: 1.5)
                )
                .shadow(color: Color.black.opacity(0.22), radius: 14, y: 6)
                .gesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { value in
                            let cx = wheelSize * 0.5
                            let cy = wheelSize * 0.5
                            let dx = Double(value.location.x - cx)
                            let dy = Double(value.location.y - cy)
                            let dist = hypot(dx, dy)
                            guard dist > Double(centerSize) * 0.45 else { return }
                            let angle = atan2(dy, dx)
                            if let prev = lastWheelAngle {
                                var delta = angle - prev
                                if delta > .pi { delta -= 2 * .pi }
                                if delta < -.pi { delta += 2 * .pi }
                                wheelAccumulator += delta
                                if abs(wheelAccumulator) > 0.22 {
                                    let step: TimeInterval = wheelAccumulator > 0 ? 5 : -5
                                    wheelAccumulator = 0
                                    Haptics.light()
                                    let nextTime = min(progress.duration, max(0, progress.currentTime + step))
                                    player.seek(to: nextTime)
                                }
                            }
                            lastWheelAngle = angle
                        }
                        .onEnded { _ in
                            lastWheelAngle = nil
                            wheelAccumulator = 0
                        }
                )

            // MENU (Top)
            Button {
                Haptics.light()
                if screenPage != 0 {
                    screenPage = 0
                } else {
                    onClose()
                }
            } label: {
                Text("MENU")
                    .font(.system(size: 13, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(palette.wheelInk)
                    .frame(width: 80, height: 42)
            }
            .buttonStyle(.plain)
            .offset(y: -(wheelSize * 0.34))

            // PREVIOUS (Left)
            Button {
                Haptics.light()
                player.previousTrack()
            } label: {
                Image(systemName: "backward.end.alt.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.wheelInk)
                    .frame(width: 56, height: 56)
            }
            .buttonStyle(.plain)
            .offset(x: -(wheelSize * 0.34))

            // NEXT (Right)
            Button {
                Haptics.light()
                player.nextTrack()
            } label: {
                Image(systemName: "forward.end.alt.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.wheelInk)
                    .frame(width: 56, height: 56)
            }
            .buttonStyle(.plain)
            .offset(x: wheelSize * 0.34)

            // PLAY / PAUSE (Bottom)
            Button {
                Haptics.light()
                player.togglePlayPause()
            } label: {
                Image(systemName: "playpause.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.wheelInk)
                    .frame(width: 72, height: 48)
            }
            .buttonStyle(.plain)
            .offset(y: wheelSize * 0.34)

            // CENTER SELECT BUTTON (cycles Now Playing -> Lyrics -> Queue)
            Button {
                Haptics.medium()
                withAnimation(.easeInOut(duration: 0.18)) {
                    screenPage = (screenPage + 1) % 3
                }
            } label: {
                Circle()
                    .fill(palette.centerButton)
                    .frame(width: centerSize, height: centerSize)
                    .overlay(
                        Circle()
                            .strokeBorder(palette.wheelEdge.opacity(0.8), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
        .frame(width: wheelSize, height: wheelSize)
    }

    private func formatClock(_ s: TimeInterval) -> String {
        guard s.isFinite && s >= 0 else { return "0:00" }
        let total = Int(s)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

// MARK: - 4. Bedside OLED Nightstand Clock Player Theme (1:1 Mochy-Inspired)

struct BedsideClockPlayerView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var theme: PlayerThemeStore
    @ObservedObject var progress: PlaybackProgressStore

    let onClose: () -> Void
    let onOpenStudio: () -> Void

    @State private var nightDim: Bool = false

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let isLandscape = W > H
            let padH: CGFloat = isLandscape ? max(geo.safeAreaInsets.leading, geo.safeAreaInsets.trailing, 24) : 22
            let padTop: CGFloat = max(geo.safeAreaInsets.top, isLandscape ? 12 : 52)
            let padBottom: CGFloat = max(geo.safeAreaInsets.bottom, isLandscape ? 16 : 30)

            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: isLandscape ? 12 : 24) {
                    // Top bar
                    HStack {
                        Button {
                            Haptics.light()
                            onClose()
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Color.white.opacity(nightDim ? 0.35 : 0.72))
                                .frame(width: 36, height: 36)
                                .background(Color.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button {
                            Haptics.light()
                            withAnimation(.easeInOut(duration: 0.3)) {
                                nightDim.toggle()
                            }
                        } label: {
                            Label(nightDim ? "Dim On" : "Night Dim", systemImage: nightDim ? "moon.fill" : "moon")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(nightDim ? Color.orange.opacity(0.85) : Color.white.opacity(0.75))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.white.opacity(0.08), in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            Haptics.light()
                            onOpenStudio()
                        } label: {
                            Image(systemName: "paintpalette.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.white.opacity(nightDim ? 0.35 : 0.72))
                                .frame(width: 36, height: 36)
                                .background(Color.white.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, padH)
                    .padding(.top, padTop)

                    if isLandscape {
                        HStack(spacing: 24) {
                            TimelineView(.periodic(from: .now, by: 1.0)) { context in
                                bedsideClockFace(date: context.date)
                            }
                            .frame(maxWidth: .infinity)
                            .onTapGesture { cycleClockStyle() }

                            if let track = player.currentTrack {
                                bedsideTrackTile(track: track)
                                    .frame(width: min(W * 0.44, 340))
                            }
                        }
                        .padding(.horizontal, padH)
                        .padding(.bottom, padBottom)
                        .frame(maxHeight: .infinity)
                    } else {
                        Spacer()

                        TimelineView(.periodic(from: .now, by: 1.0)) { context in
                            bedsideClockFace(date: context.date)
                        }
                        .onTapGesture { cycleClockStyle() }

                        Spacer()

                        if let track = player.currentTrack {
                            bedsideTrackTile(track: track)
                                .padding(.horizontal, padH)
                                .padding(.bottom, padBottom)
                        }
                    }
                }
            }
            .frame(width: W, height: H)
            .clipped()
        }
    }

    private func cycleClockStyle() {
        Haptics.light()
        let all = BedsideClockStyle.allCases
        if let idx = all.firstIndex(of: theme.bedsideClock) {
            withAnimation(.easeInOut(duration: 0.25)) {
                theme.bedsideClock = all[(idx + 1) % all.count]
            }
        }
    }

    private func bedsideTrackTile(track: Track) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                ArtworkImageView(
                    candidates: player.currentArtworkCandidates.isEmpty ? track.highResArtworkCandidates : player.currentArtworkCandidates,
                    size: 56,
                    cornerRadius: 12
                )
                .opacity(nightDim ? 0.55 : 1.0)

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title)
                        .font(.headline)
                        .foregroundStyle(Color.white.opacity(nightDim ? 0.65 : 0.96))
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(nightDim ? 0.40 : 0.62))
                        .lineLimit(1)
                }
                Spacer()
            }

            // Thin progress bar
            GeometryReader { geo in
                let frac = progress.duration > 0 ? min(1, max(0, progress.currentTime / progress.duration)) : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.14))
                    Capsule()
                        .fill(nightDim ? Color.orange.opacity(0.7) : Color.white.opacity(0.88))
                        .frame(width: max(4, geo.size.width * CGFloat(frac)))
                }
            }
            .frame(height: 3.5)

            HStack(spacing: 42) {
                Button {
                    Haptics.light()
                    player.previousTrack()
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.title3)
                        .foregroundStyle(Color.white.opacity(nightDim ? 0.55 : 0.88))
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.light()
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 46))
                        .foregroundStyle(nightDim ? Color.orange.opacity(0.82) : Color.white)
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.light()
                    player.nextTrack()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.title3)
                        .foregroundStyle(Color.white.opacity(nightDim ? 0.55 : 0.88))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.75)
        )
    }

    @ViewBuilder
    private func bedsideClockFace(date: Date) -> some View {
        let ink = nightDim ? Color.orange.opacity(0.72) : Color.white
        let subInk = nightDim ? Color.orange.opacity(0.45) : Color.white.opacity(0.55)

        VStack(spacing: 8) {
            switch theme.bedsideClock {
            case .big:
                Text(date, format: .dateTime.hour().minute())
                    .font(.system(size: 82, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(ink)
            case .minimal:
                Text(date, format: .dateTime.hour().minute().second())
                    .font(.system(size: 52, weight: .light, design: .rounded).monospacedDigit())
                    .foregroundStyle(ink)
            case .split:
                VStack(spacing: -14) {
                    Text(date, format: .dateTime.hour())
                        .font(.system(size: 92, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(ink)
                    Text(date, format: .dateTime.minute())
                        .font(.system(size: 92, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(ink.opacity(0.72))
                }
            }

            Text(date, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                .font(.subheadline.weight(.medium))
                .foregroundStyle(subInk)
        }
    }
}
