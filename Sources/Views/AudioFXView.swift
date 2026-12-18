import SwiftUI
import UIKit

// MARK: - Nvirya Sound Studio (Mochy Audio Lab-Inspired Live Animated DSP Suite)

struct AudioFXView: View {
    @EnvironmentObject private var audioFX: AudioFXManager
    @EnvironmentObject private var player: AudioPlayerManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    outputAndCompareHeader
                    loudnessStudioCard
                    equalizerStudioCard
                    reverbStudioCard
                    spatial8DStudioCard
                    vibeAndBalanceCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Sound Studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset") {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                            audioFX.resetAll()
                        }
                    }
                    .disabled(!audioFX.hasActiveEffects)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .tint(Brand.accent)
    }

    // MARK: - Output Route + Hold-to-Compare A/B Header

    private var outputAndCompareHeader: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Brand.accent.opacity(0.14))
                    .frame(width: 42, height: 42)
                Image(systemName: audioFX.outputRouteIcon)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Brand.accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(audioFX.outputRouteName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                Text(audioFX.isTemporarilyBypassed ? "Bypassed (Original Dry Audio)" : (audioFX.hasActiveEffects ? "Real-Time DSP Active" : "Direct Clean Output"))
                    .font(.caption)
                    .foregroundStyle(audioFX.isTemporarilyBypassed ? Color.orange : (audioFX.hasActiveEffects ? Brand.accent : Color.secondary))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(audioFX.isTemporarilyBypassed ? "Dry A" : "Hold A/B")
                .font(.caption.weight(.bold))
                .foregroundStyle(audioFX.isTemporarilyBypassed ? Color.white : Brand.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    audioFX.isTemporarilyBypassed ? Color.orange : Brand.accent.opacity(0.12),
                    in: Capsule()
                )
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            if !audioFX.isTemporarilyBypassed {
                                Haptics.light()
                                audioFX.isTemporarilyBypassed = true
                            }
                        }
                        .onEnded { _ in
                            if audioFX.isTemporarilyBypassed {
                                Haptics.light()
                                audioFX.isTemporarilyBypassed = false
                            }
                        }
                )
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - 1. Loudness Enhancer Card (Mochy LoudnessPicture Scrolling Limiter Canvas)

    private var loudnessStudioCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            LoudnessMeterCanvas(
                enabled: audioFX.loudnessEnabled && !audioFX.isTemporarilyBypassed,
                amount: Double(audioFX.loudnessAmount) / 100.0,
                isPlaying: player.isPlaying
            )
            .frame(height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Loudness Enhancer")
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                    Text("Perceptual contour boost with soft ceiling limiter")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Toggle("", isOn: $audioFX.loudnessEnabled)
                    .labelsHidden()
            }

            if audioFX.loudnessEnabled {
                VStack(spacing: 6) {
                    HStack {
                        Text("Boost Intensity")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.secondary)
                        Spacer()
                        Text("+\(Int(audioFX.loudnessAmount))%")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(Brand.accent)
                    }
                    Slider(value: $audioFX.loudnessAmount, in: 0...100, step: 1)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: audioFX.loudnessEnabled)
    }

    // MARK: - 2. 10-Band Equalizer Card (Smooth Spline Curve + Live Spectrum + Sliders)

    private var equalizerStudioCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            EQSplineGraphCanvas(
                bands: audioFX.eqBands,
                enabled: audioFX.eqEnabled && !audioFX.isTemporarilyBypassed,
                isPlaying: player.isPlaying
            )
            .frame(height: 126)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("10-Band Equalizer")
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                    Text(audioFX.eqEnabled ? audioFX.eqPreset.title : "Tap a preset or drag any frequency band")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Toggle("", isOn: $audioFX.eqEnabled)
                    .labelsHidden()
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(EQPreset.allCases.filter { $0 != .custom }) { preset in
                        let selected = audioFX.eqPreset == preset && audioFX.eqEnabled
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                audioFX.selectEQPreset(preset)
                            }
                        } label: {
                            Text(preset.shortTitle)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(selected ? Color.white : Color.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    selected ? Brand.accent : Color(uiColor: .tertiarySystemFill),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if audioFX.eqEnabled {
                HStack(spacing: 4) {
                    ForEach(0..<10, id: \.self) { idx in
                        eqBandColumn(index: idx)
                    }
                }
                .padding(.top, 4)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: audioFX.eqEnabled)
    }

    private func eqBandColumn(index: Int) -> some View {
        let gain = audioFX.eqBands.indices.contains(index) ? audioFX.eqBands[index] : 0
        let normalized = CGFloat((gain + 12.0) / 24.0)
        return VStack(spacing: 6) {
            Text(String(format: "%+.0f", gain))
                .font(.system(size: 8.5, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(abs(gain) > 0.4 ? Brand.accent : Color.secondary)

            GeometryReader { geo in
                let h = max(1, geo.size.height)
                let thumbY = h * (1.0 - normalized)
                ZStack(alignment: .bottom) {
                    Capsule()
                        .fill(Color(uiColor: .tertiarySystemFill))
                        .frame(width: 5)
                        .frame(maxHeight: .infinity)

                    let midY = h * 0.5
                    let barY = min(midY, thumbY)
                    let barH = max(3, abs(thumbY - midY))
                    Capsule()
                        .fill(Brand.accent)
                        .frame(width: 5, height: barH)
                        .position(x: geo.size.width * 0.5, y: barY + barH * 0.5)

                    Circle()
                        .fill(Color.white)
                        .frame(width: 14, height: 14)
                        .overlay(Circle().strokeBorder(Brand.accent, lineWidth: 2))
                        .shadow(color: Color.black.opacity(0.18), radius: 2, y: 1)
                        .position(x: geo.size.width * 0.5, y: min(max(7, thumbY), h - 7))
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let ratio = 1.0 - min(1, max(0, value.location.y / h))
                            let newGain = Float((ratio * 24.0) - 12.0)
                            audioFX.setBand(index, gain: (newGain * 2).rounded() / 2)
                        }
                )
            }
            .frame(height: 112)

            Text(AudioFXManager.bandLabels[index])
                .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 3. Reverb Studio Card (Mochy ReverbPicture Speaker-to-Wall Bouncing Waves)

    private var reverbStudioCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ReverbBounceCanvas(
                enabled: audioFX.reverbEnabled && !audioFX.isTemporarilyBypassed,
                roomDecay: audioFX.reverbPreset.decaySeconds,
                wetMix: Double(audioFX.reverbMix) / 65.0,
                isPlaying: player.isPlaying
            )
            .frame(height: 116)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Acoustic Reverb")
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                    Text("Live wall reflection & room decay simulation")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Toggle("", isOn: $audioFX.reverbEnabled)
                    .labelsHidden()
            }

            if audioFX.reverbEnabled {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(ReverbRoomPreset.allCases) { room in
                            let selected = audioFX.reverbPreset == room
                            Button {
                                Haptics.selection()
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                                    audioFX.reverbPreset = room
                                }
                            } label: {
                                Text(room.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? Color.white : Color.primary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        selected ? Brand.accent : Color(uiColor: .tertiarySystemFill),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(spacing: 6) {
                    HStack {
                        Text("Wet / Dry Mix")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.secondary)
                        Spacer()
                        Text("\(Int(audioFX.reverbMix))% · \(String(format: "%.1fs", audioFX.reverbPreset.decaySeconds))")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(Brand.accent)
                    }
                    Slider(value: $audioFX.reverbMix, in: 0...65, step: 1)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: audioFX.reverbEnabled)
    }

    // MARK: - 4. 8D Spatial Audio Card (Mochy Orbit Radar Canvas)

    private var spatial8DStudioCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SpatialOrbitCanvas(
                enabled: audioFX.spatial8DEnabled && !audioFX.isTemporarilyBypassed,
                cycleSeconds: audioFX.spatial8DSpeed,
                isPlaying: player.isPlaying
            )
            .frame(height: 126)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("8D Spatial Orbit")
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                    Text("360-degree binaural pan rotation around your head")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Toggle("", isOn: $audioFX.spatial8DEnabled)
                    .labelsHidden()
            }

            if audioFX.spatial8DEnabled {
                VStack(spacing: 6) {
                    HStack {
                        Text("Orbit Speed")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.secondary)
                        Spacer()
                        Text("\(String(format: "%.1f", audioFX.spatial8DSpeed))s / orbit")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(Brand.accent)
                    }
                    Slider(value: $audioFX.spatial8DSpeed, in: 4...16, step: 0.5)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: audioFX.spatial8DEnabled)
    }

    // MARK: - 5. Vibe Mode & Stereo Balance Card

    private var vibeAndBalanceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Vibe & Stereo Field")
                .font(.headline)
                .foregroundStyle(Color.primary)

            HStack(spacing: 8) {
                ForEach(AudioVibeMode.allCases) { mode in
                    let selected = audioFX.vibeMode == mode
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                            audioFX.applyVibeMode(mode)
                        }
                    } label: {
                        Text(mode.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(selected ? Color.white : Color.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(
                                selected ? Brand.accent : Color(uiColor: .tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()

            VStack(spacing: 6) {
                HStack {
                    Text("Stereo Balance")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.secondary)
                    Spacer()
                    Text(balanceLabel)
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(abs(audioFX.stereoBalance) > 0.03 ? Brand.accent : Color.secondary)
                }
                HStack(spacing: 10) {
                    Text("L")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.secondary)
                    Slider(value: $audioFX.stereoBalance, in: -1...1, step: 0.05)
                    Text("R")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.secondary)
                }
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var balanceLabel: String {
        if abs(audioFX.stereoBalance) < 0.04 { return "Center" }
        let pct = Int(abs(audioFX.stereoBalance) * 100)
        return audioFX.stereoBalance < 0 ? "L \(pct)%" : "R \(pct)%"
    }
}

// MARK: - Live Animated DSP Canvases (Mochy Audio Lab Visual Engine)

private struct LoudnessMeterCanvas: View {
    let enabled: Bool
    let amount: Double
    let isPlaying: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isPlaying && !enabled)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let bg = LinearGradient(
                    colors: [Color(red: 0.06, green: 0.08, blue: 0.14), Color(red: 0.04, green: 0.05, blue: 0.09)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(bg, startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))

                let top: CGFloat = 16
                let bottom = size.height - 14
                let span = bottom - top
                let ceilingY = top + 6

                // Dashed ceiling limiter line (-0.5 dB)
                var ceilingPath = Path()
                ceilingPath.move(to: CGPoint(x: 12, y: ceilingY))
                ceilingPath.addLine(to: CGPoint(x: size.width - 12, y: ceilingY))
                ctx.stroke(
                    ceilingPath,
                    with: .color(enabled ? Brand.accent.opacity(0.85) : Color.white.opacity(0.22)),
                    style: StrokeStyle(lineWidth: 1.2, dash: [4, 4])
                )

                let barCount = 44
                let usableW = size.width - 24
                let step = usableW / CGFloat(barCount)
                let barW = max(2.2, step * 0.56)

                for i in 0..<barCount {
                    let phase = t * (isPlaying ? 3.2 : 0.9) - Double(i) * 0.24
                    let raw = 0.26 + 0.22 * sin(phase) + 0.14 * sin(phase * 2.3 + 1.1) + 0.08 * cos(phase * 4.1)
                    let baseNorm = min(0.86, max(0.08, raw))
                    let boostNorm = enabled ? min(0.97, baseNorm + amount * 0.42 * (1.0 - baseNorm * 0.45)) : baseNorm

                    let x = 12 + CGFloat(i) * step
                    let yIn = bottom - CGFloat(baseNorm) * span
                    let yOut = max(ceilingY + 2, bottom - CGFloat(boostNorm) * span)

                    // Lifted boosted region
                    if enabled && yOut < yIn {
                        let liftRect = CGRect(x: x, y: yOut, width: barW, height: yIn - yOut)
                        ctx.fill(Path(roundedRect: liftRect, cornerRadius: 1.5), with: .color(Brand.accent.opacity(0.88)))
                    }
                    // Base dry signal bar
                    let dryRect = CGRect(x: x, y: yIn, width: barW, height: bottom - yIn)
                    ctx.fill(Path(roundedRect: dryRect, cornerRadius: 1.5), with: .color(Color.white.opacity(enabled ? 0.42 : 0.25)))
                }
            }
        }
    }
}

private struct EQSplineGraphCanvas: View {
    let bands: [Float]
    let enabled: Bool
    let isPlaying: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isPlaying)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                ctx.fill(
                    Path(CGRect(origin: .zero, size: size)),
                    with: .color(Color(red: 0.05, green: 0.07, blue: 0.12))
                )

                let padX: CGFloat = 14
                let padY: CGFloat = 16
                let usableW = size.width - padX * 2
                let usableH = size.height - padY * 2
                let midY = padY + usableH * 0.5

                // Subtle zero dB centerline
                var zeroLine = Path()
                zeroLine.move(to: CGPoint(x: padX, y: midY))
                zeroLine.addLine(to: CGPoint(x: size.width - padX, y: midY))
                ctx.stroke(zeroLine, with: .color(Color.white.opacity(0.14)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

                // Ambient live spectrum bars behind EQ spline
                let specCount = 30
                let specStep = usableW / CGFloat(specCount)
                for i in 0..<specCount {
                    let wave = 0.2 + 0.35 * abs(sin(t * (isPlaying ? 3.8 : 0.6) + Double(i) * 0.38))
                    let barH = CGFloat(wave) * usableH * 0.55
                    let rect = CGRect(x: padX + CGFloat(i) * specStep, y: size.height - padY - barH, width: max(2, specStep * 0.45), height: barH)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(Brand.accent.opacity(enabled ? 0.20 : 0.08)))
                }

                // Compute 10 band control points
                let pts: [CGPoint] = (0..<10).map { idx in
                    let g = (enabled && bands.indices.contains(idx)) ? CGFloat(bands[idx]) : 0
                    let x = padX + (CGFloat(idx) / 9.0) * usableW
                    let y = midY - (g / 12.0) * (usableH * 0.46)
                    return CGPoint(x: x, y: y)
                }

                var curve = Path()
                curve.move(to: pts[0])
                for i in 0..<(pts.count - 1) {
                    let p0 = pts[i]
                    let p1 = pts[i + 1]
                    let midX = (p0.x + p1.x) * 0.5
                    curve.addCurve(to: p1, control1: CGPoint(x: midX, y: p0.y), control2: CGPoint(x: midX, y: p1.y))
                }

                var fillPath = curve
                fillPath.addLine(to: CGPoint(x: pts.last!.x, y: size.height - padY))
                fillPath.addLine(to: CGPoint(x: pts[0].x, y: size.height - padY))
                fillPath.closeSubpath()

                let fillGrad = Gradient(colors: [
                    (enabled ? Brand.accent : Color.white).opacity(0.38),
                    (enabled ? Brand.accent : Color.white).opacity(0.02)
                ])
                ctx.fill(fillPath, with: .linearGradient(fillGrad, startPoint: CGPoint(x: 0, y: padY), endPoint: CGPoint(x: 0, y: size.height - padY)))

                ctx.stroke(curve, with: .color(enabled ? Brand.accent : Color.white.opacity(0.45)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

                for pt in pts {
                    let dot = CGRect(x: pt.x - 3.2, y: pt.y - 3.2, width: 6.4, height: 6.4)
                    ctx.fill(Path(ellipseIn: dot), with: .color(enabled ? Color.white : Color.white.opacity(0.5)))
                }
            }
        }
    }
}

private struct ReverbBounceCanvas: View {
    let enabled: Bool
    let roomDecay: Double
    let wetMix: Double
    let isPlaying: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                ctx.fill(
                    Path(CGRect(origin: .zero, size: size)),
                    with: .color(Color(red: 0.05, green: 0.07, blue: 0.12))
                )

                let w = size.width
                let h = size.height
                let cy = h * 0.5
                let speakerX = w * 0.14
                let backX = w * 0.06
                let roomNorm = min(1.0, max(0.0, (roomDecay - 0.5) / 3.4))
                let wallX = w * CGFloat(0.54 + 0.36 * roomNorm)
                let speed = w * 0.38
                let span = max(20, wallX - backX)
                let period = isPlaying ? 0.95 : 1.35

                var wallFlash: Double = 0

                for k in 0..<6 {
                    let age = (t - Double(k) * period).truncatingRemainder(dividingBy: period * 6)
                    let positiveAge = age < 0 ? age + period * 6 : age
                    let d = CGFloat(positiveAge) * speed
                    let firstLeg = wallX - speakerX

                    if d <= firstLeg || !enabled {
                        let x = speakerX + d
                        if x < w + 16 {
                            let fade = exp(-Double(d) / Double(w * 1.6)) * (d > firstLeg ? 0.25 : 0.95)
                            drawArcWave(ctx: &ctx, x: x, cy: cy, h: h, radius: max(12, d * 0.32), rightward: true, alpha: fade, color: Color.white)
                        }
                    } else {
                        let past = d - firstLeg
                        let bounces = 1 + Int(past / span)
                        let inLeg = past.truncatingRemainder(dividingBy: span)
                        let rightward = (bounces % 2 == 0)
                        let x = rightward ? (backX + inLeg) : (wallX - inLeg)
                        let echoAlpha = pow(0.62 + 0.22 * roomNorm, Double(bounces)) * exp(-Double(d) / Double(w * 2.4)) * (0.35 + 0.65 * wetMix)
                        if echoAlpha > 0.03 {
                            if !rightward && inLeg < span * 0.10 {
                                wallFlash = max(wallFlash, echoAlpha * (1.0 - Double(inLeg / (span * 0.10))))
                            }
                            drawArcWave(ctx: &ctx, x: x, cy: cy, h: h, radius: min(h * 0.38, 16 + d * 0.14), rightward: rightward, alpha: echoAlpha, color: Brand.accent)
                        }
                    }
                }

                // Acoustic reflection wall (slides with Room Size & flashes on wave impact)
                let wallH = h * 0.64
                let wallRect = CGRect(x: wallX, y: cy - wallH * 0.5, width: 5, height: wallH)
                let wallAlpha = min(1.0, (enabled ? 0.45 : 0.18) + wallFlash * 0.65)
                ctx.fill(Path(roundedRect: wallRect, cornerRadius: 2.5), with: .color(enabled ? Brand.accent.opacity(wallAlpha) : Color.white.opacity(wallAlpha)))

                // Speaker emitter on left
                let spkRect = CGRect(x: speakerX - 11, y: cy - 11, width: 22, height: 22)
                ctx.fill(Path(ellipseIn: spkRect), with: .color(Color.white.opacity(0.16)))
                ctx.fill(Path(ellipseIn: CGRect(x: speakerX - 5, y: cy - 5, width: 10, height: 10)), with: .color(Color.white))
            }
        }
    }

    private func drawArcWave(ctx: inout GraphicsContext, x: CGFloat, cy: CGFloat, h: CGFloat, radius: CGFloat, rightward: Bool, alpha: Double, color: Color) {
        let clampedR = min(radius, h * 0.40)
        var arc = Path()
        let startAngle = Angle.degrees(rightward ? -52 : 128)
        let endAngle = Angle.degrees(rightward ? 52 : 232)
        arc.addArc(center: CGPoint(x: x - (rightward ? clampedR : -clampedR), y: cy), radius: clampedR, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        ctx.stroke(arc, with: .color(color.opacity(min(1, max(0, alpha)))), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
    }
}

private struct SpatialOrbitCanvas: View {
    let enabled: Bool
    let cycleSeconds: Double
    let isPlaying: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let period = max(4.0, cycleSeconds)
            let angle = enabled ? (t.truncatingRemainder(dividingBy: period) / period) * Double.pi * 2.0 : 0.0

            Canvas { ctx, size in
                ctx.fill(
                    Path(CGRect(origin: .zero, size: size)),
                    with: .color(Color(red: 0.05, green: 0.07, blue: 0.12))
                )

                let cx = size.width * 0.5
                let cy = size.height * 0.5
                let rx = min(size.width * 0.36, 118)
                let ry = min(size.height * 0.34, 42)

                // Outer & inner acoustic rings
                let outerRect = CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)
                ctx.stroke(Path(ellipseIn: outerRect), with: .color(Color.white.opacity(0.14)), style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))

                let innerRect = CGRect(x: cx - rx * 0.52, y: cy - ry * 0.52, width: rx * 1.04, height: ry * 1.04)
                ctx.stroke(Path(ellipseIn: innerRect), with: .color(Color.white.opacity(0.08)), lineWidth: 1)

                // Trailing glowing arc
                if enabled {
                    for step in 1...14 {
                        let trailA = angle - Double(step) * 0.09
                        let tx = cx + CGFloat(cos(trailA)) * rx
                        let ty = cy + CGFloat(sin(trailA)) * ry
                        let fade = Double(15 - step) / 15.0
                        let r = CGFloat(2.0 + fade * 3.5)
                        ctx.fill(Path(ellipseIn: CGRect(x: tx - r, y: ty - r, width: r * 2, height: r * 2)), with: .color(Brand.accent.opacity(fade * 0.55)))
                    }
                }

                // Active sound source orb
                let ox = cx + CGFloat(cos(angle)) * rx
                let oy = cy + CGFloat(sin(angle)) * ry
                let haloR: CGFloat = enabled ? 14 : 9
                ctx.fill(Path(ellipseIn: CGRect(x: ox - haloR, y: oy - haloR, width: haloR * 2, height: haloR * 2)), with: .color((enabled ? Brand.accent : Color.white).opacity(0.28)))
                ctx.fill(Path(ellipseIn: CGRect(x: ox - 5.5, y: oy - 5.5, width: 11, height: 11)), with: .color(enabled ? Color.white : Color.white.opacity(0.45)))

                // Listener center node
                ctx.fill(Path(ellipseIn: CGRect(x: cx - 14, y: cy - 14, width: 28, height: 28)), with: .color(Brand.accent.opacity(0.22)))
                ctx.fill(Path(ellipseIn: CGRect(x: cx - 6, y: cy - 6, width: 12, height: 12)), with: .color(Color.white))
            }
        }
    }
}
