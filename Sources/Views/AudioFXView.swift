import SwiftUI

struct AudioFXView: View {
    @EnvironmentObject private var audioFX: AudioFXManager
    @EnvironmentObject private var player: AudioPlayerManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                outputAndCompareSection
                vibeModeSection
                dynamicsAndBalanceSection
                equalizerSection
                reverbSection
                spatial8DSection
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Sound & Effects")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Reset") {
                        Haptics.medium()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            audioFX.resetAll()
                        }
                    }
                    .foregroundStyle(audioFX.hasActiveEffects ? Brand.accent : Color.secondary)
                    .disabled(!audioFX.hasActiveEffects)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Brand.accent)
                }
            }
            .onAppear {
                audioFX.refreshOutputRoute()
            }
        }
        .tint(Brand.accent)
    }

    // MARK: - 1. Output Route, Codec & Hold-to-Compare A/B Bypass

    private var outputAndCompareSection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: audioFX.outputRouteIcon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Brand.accent)
                    .frame(width: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(audioFX.outputRouteName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)

                    Text(player.audioQualityLabel ?? "Native DSP Engine")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                // Press-and-hold A/B Bypass button to hear Dry vs Wet live
                Text(audioFX.isTemporarilyBypassed ? "Original" : "Hold A/B")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(
                        audioFX.isTemporarilyBypassed
                            ? Color.white
                            : (audioFX.hasActiveEffects ? Brand.accent : Color.secondary)
                    )
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        audioFX.isTemporarilyBypassed
                            ? Color.orange
                            : (audioFX.hasActiveEffects ? Brand.accent.opacity(0.12) : Color(uiColor: .secondarySystemFill)),
                        in: Capsule(style: .continuous)
                    )
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { _ in
                                guard audioFX.hasActiveEffects, !audioFX.isTemporarilyBypassed else { return }
                                Haptics.light()
                                audioFX.isTemporarilyBypassed = true
                            }
                            .onEnded { _ in
                                guard audioFX.isTemporarilyBypassed else { return }
                                audioFX.isTemporarilyBypassed = false
                            }
                    )
                    .opacity(audioFX.hasActiveEffects ? 1.0 : 0.55)
            }
            .padding(.vertical, 2)
        } footer: {
            Text("Hold A/B to temporarily bypass all effects and compare with the original audio.")
        }
    }

    // MARK: - 2. Vibe & Tempo

    private var vibeModeSection: some View {
        Section {
            Picker("Vibe Mode", selection: Binding(
                get: { audioFX.vibeMode },
                set: { newMode in
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        audioFX.applyVibeMode(newMode)
                    }
                }
            )) {
                Text("Normal").tag(AudioVibeMode.normal)
                Text("Slowed + Reverb").tag(AudioVibeMode.slowedReverb)
                Text("Nightcore").tag(AudioVibeMode.nightcore)
            }
            .pickerStyle(.segmented)
            .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
        } header: {
            Text("Vibe & Tempo")
        } footer: {
            switch audioFX.vibeMode {
            case .normal:
                Text("Standard 1.0x playback speed and original pitch.")
            case .slowedReverb:
                Text("0.85x speed with subtle pitch down and Medium Hall reverb.")
            case .nightcore:
                Text("1.20x speed with bright pitch shift.")
            }
        }
    }

    // MARK: - 3. Loudness Enhancer & Stereo Balance

    private var balanceLabel: String {
        if abs(audioFX.stereoBalance) < 0.03 { return "Center" }
        let pct = Int(abs(audioFX.stereoBalance) * 100)
        return audioFX.stereoBalance < 0 ? "L \(pct)%" : "R \(pct)%"
    }

    private var dynamicsAndBalanceSection: some View {
        Section("Dynamics & Balance") {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: Binding(
                    get: { audioFX.loudnessEnabled },
                    set: { newVal in
                        Haptics.light()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            audioFX.loudnessEnabled = newVal
                        }
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Loudness Enhancer")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.primary)
                        Text(audioFX.loudnessEnabled ? "+\(String(format: "%.1f", (audioFX.loudnessAmount / 100.0) * 6.0)) dB perceived boost" : "Off")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(audioFX.loudnessEnabled ? Brand.accent : Color.secondary)
                    }
                }
                .tint(Brand.accent)

                if audioFX.loudnessEnabled {
                    HStack(spacing: 10) {
                        Image(systemName: "speaker.wave.1.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Slider(value: $audioFX.loudnessAmount, in: 0...100, step: 1)
                            .tint(Brand.accent)
                        Image(systemName: "speaker.wave.3.fill")
                            .font(.caption)
                            .foregroundStyle(Brand.accent)
                    }

                    // Live loudness gain preview meter
                    GeometryReader { geo in
                        let ratio = CGFloat(audioFX.loudnessAmount / 100.0)
                        ZStack(alignment: .leading) {
                            Capsule(style: .continuous)
                                .fill(Color(uiColor: .secondarySystemFill))
                            Capsule(style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Brand.accent.opacity(0.7), Brand.accent],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(8, geo.size.width * ratio))
                        }
                    }
                    .frame(height: 5)
                    .animation(.easeOut(duration: 0.15), value: audioFX.loudnessAmount)
                }
            }
            .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Stereo Balance")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Button {
                        Haptics.light()
                        withAnimation(.easeOut(duration: 0.18)) {
                            audioFX.stereoBalance = 0
                        }
                    } label: {
                        Text(balanceLabel)
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(abs(audioFX.stereoBalance) > 0.03 ? Brand.accent : Color.secondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(abs(audioFX.stereoBalance) < 0.03)
                }

                HStack(spacing: 10) {
                    Text("L")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Slider(value: $audioFX.stereoBalance, in: -1...1, step: 0.05)
                        .tint(Brand.accent)
                    Text("R")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - 4. 10-Band Equalizer with Live Frequency Curve Preview

    private var equalizerSection: some View {
        Section("10-Band Equalizer") {
            Toggle(isOn: Binding(
                get: { audioFX.eqEnabled },
                set: { newVal in
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        audioFX.eqEnabled = newVal
                    }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Equalizer")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                    Text(audioFX.eqEnabled ? audioFX.eqPreset.title : "Off")
                        .font(.caption)
                        .foregroundStyle(audioFX.eqEnabled ? Brand.accent : Color.secondary)
                }
            }
            .tint(Brand.accent)

            // Live EQ Response Curve Preview
            EQFrequencyCurvePreview(
                bands: audioFX.eqBands,
                isActive: audioFX.eqEnabled && !audioFX.isTemporarilyBypassed
            )
            .frame(height: 68)
            .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 6, trailing: 16))

            // Preset selector pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(EQPreset.allCases.filter { $0 != .custom }) { preset in
                        let selected = audioFX.eqEnabled && audioFX.eqPreset == preset
                        Button {
                            Haptics.light()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                audioFX.selectEQPreset(preset)
                            }
                        } label: {
                            Text(preset.shortTitle)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(selected ? Color.white : Color.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    selected ? Brand.accent : Color(uiColor: .secondarySystemFill),
                                    in: Capsule(style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }

            // 10-Band vertical sliders
            HStack(spacing: 4) {
                ForEach(0..<10, id: \.self) { idx in
                    VerticalEQSlider(
                        label: AudioFXManager.bandLabels[idx],
                        value: Binding(
                            get: { audioFX.eqBands[idx] },
                            set: { audioFX.setBand(idx, gain: $0) }
                        ),
                        isEnabled: audioFX.eqEnabled
                    )
                }
            }
            .frame(height: 170)
            .padding(.vertical, 4)
            .opacity(audioFX.eqEnabled ? 1.0 : 0.45)
        }
    }

    // MARK: - 5. Reverb with Live Decay Wave Preview

    private var reverbSection: some View {
        Section("Reverb") {
            Toggle(isOn: Binding(
                get: { audioFX.reverbEnabled },
                set: { newVal in
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        audioFX.reverbEnabled = newVal
                    }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Acoustic Reverb")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                    Text(
                        audioFX.reverbEnabled
                            ? "\(audioFX.reverbPreset.title) · \(Int(audioFX.reverbMix))% · \(String(format: "%.1fs", audioFX.reverbPreset.decaySeconds)) tail"
                            : "Off"
                    )
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(audioFX.reverbEnabled ? Brand.accent : Color.secondary)
                }
            }
            .tint(Brand.accent)

            // Live Reverb Decay Envelope Preview
            ReverbDecayPreview(
                decaySeconds: audioFX.reverbPreset.decaySeconds,
                wetMix: Double(audioFX.reverbMix) / 65.0,
                isActive: audioFX.reverbEnabled && !audioFX.isTemporarilyBypassed
            )
            .frame(height: 58)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

            Picker("Room Space", selection: $audioFX.reverbPreset) {
                ForEach(ReverbRoomPreset.allCases) { room in
                    Text(room.title).tag(room)
                }
            }
            .disabled(!audioFX.reverbEnabled)
            .opacity(audioFX.reverbEnabled ? 1.0 : 0.45)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Wet / Dry Mix")
                        .font(.subheadline)
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Text("\(Int(audioFX.reverbMix))%")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                Slider(value: $audioFX.reverbMix, in: 0...65, step: 1)
                    .tint(Brand.accent)
            }
            .disabled(!audioFX.reverbEnabled)
            .opacity(audioFX.reverbEnabled ? 1.0 : 0.45)
        }
    }

    // MARK: - 6. 8D Spatial Audio with Live Orbit Radar Preview

    private var spatial8DSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { audioFX.spatial8DEnabled },
                set: { newVal in
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        audioFX.spatial8DEnabled = newVal
                    }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("8D Surround Pan")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                    Text(audioFX.spatial8DEnabled ? "Orbiting · \(String(format: "%.0fs", audioFX.spatial8DSpeed)) / cycle" : "Off")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(audioFX.spatial8DEnabled ? Brand.accent : Color.secondary)
                }
            }
            .tint(Brand.accent)

            // Live 8D Spatial Orbit Radar Preview
            Spatial8DOrbitPreview(
                pan: audioFX.liveSpatialPan,
                isActive: audioFX.spatial8DEnabled && !audioFX.isTemporarilyBypassed
            )
            .frame(height: 92)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Rotation Speed")
                        .font(.subheadline)
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Text("\(String(format: "%.0fs", audioFX.spatial8DSpeed)) / cycle")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                Slider(value: $audioFX.spatial8DSpeed, in: 4...16, step: 1)
                    .tint(Brand.accent)
            }
            .disabled(!audioFX.spatial8DEnabled)
            .opacity(audioFX.spatial8DEnabled ? 1.0 : 0.45)
        } header: {
            Text("8D Spatial Audio")
        } footer: {
            Text("Best experienced with headphones or AirPods.")
        }
    }
}

// MARK: - Live EQ Frequency Response Curve Preview

private struct EQFrequencyCurvePreview: View {
    let bands: [Float]
    let isActive: Bool

    var body: some View {
        Canvas { context, size in
            let midY = size.height * 0.5
            let padX: CGFloat = 6
            let usableW = max(1, size.width - padX * 2)
            let count = max(2, bands.count)

            // 0 dB dashed center reference line
            var zeroLine = Path()
            zeroLine.move(to: CGPoint(x: padX, y: midY))
            zeroLine.addLine(to: CGPoint(x: size.width - padX, y: midY))
            context.stroke(
                zeroLine,
                with: .color(Color.secondary.opacity(0.25)),
                style: StrokeStyle(lineWidth: 1, dash: [3, 3])
            )

            // Compute band control points
            let points: [CGPoint] = (0..<count).map { i in
                let x = padX + usableW * CGFloat(i) / CGFloat(count - 1)
                let gain = CGFloat(min(12, max(-12, i < bands.count ? bands[i] : 0)))
                let y = midY - (gain / 12.0) * (size.height * 0.42)
                return CGPoint(x: x, y: y)
            }

            // Smooth Catmull-Rom-like quadratic curve through points
            var curve = Path()
            if let first = points.first {
                curve.move(to: first)
                for i in 1..<points.count {
                    let prev = points[i - 1]
                    let curr = points[i]
                    let mid = CGPoint(x: (prev.x + curr.x) * 0.5, y: (prev.y + curr.y) * 0.5)
                    curve.addQuadCurve(to: mid, control: prev)
                }
                if let last = points.last {
                    curve.addLine(to: last)
                }
            }

            let strokeColor = isActive ? Brand.accent : Color.secondary.opacity(0.55)

            // Soft fill under curve to 0 dB line
            var fillPath = curve
            if let last = points.last, let first = points.first {
                fillPath.addLine(to: CGPoint(x: last.x, y: midY))
                fillPath.addLine(to: CGPoint(x: first.x, y: midY))
                fillPath.closeSubpath()
            }
            context.fill(
                fillPath,
                with: .color(strokeColor.opacity(isActive ? 0.14 : 0.06))
            )

            context.stroke(
                curve,
                with: .color(strokeColor),
                style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
            )
        }
        .background(Color(uiColor: .secondarySystemFill).opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - Live Reverb Acoustic Decay Wave Preview

private struct ReverbDecayPreview: View {
    let decaySeconds: Double
    let wetMix: Double // 0...1
    let isActive: Bool

    var body: some View {
        Canvas { context, size in
            let barCount = 34
            let spacing: CGFloat = 3
            let totalSpacing = spacing * CGFloat(barCount - 1)
            let barW = max(2, (size.width - 16 - totalSpacing) / CGFloat(barCount))
            let midY = size.height * 0.5
            let maxH = size.height * 0.42

            // Longer decaySeconds -> slower exponential falloff
            let decayRate = 4.2 / max(0.5, decaySeconds)

            for i in 0..<barCount {
                let t = Double(i) / Double(barCount - 1)
                let dryPulse = i == 0 ? 1.0 : (i == 1 ? 0.72 : 0.0)
                let tail = exp(-t * decayRate) * (0.28 + 0.72 * wetMix)
                let amp = max(0.08, min(1.0, max(dryPulse, tail)))
                let h = maxH * CGFloat(amp)
                let x = 8 + CGFloat(i) * (barW + spacing)
                let rect = CGRect(x: x, y: midY - h, width: barW, height: h * 2)

                let color: Color = {
                    if !isActive { return Color.secondary.opacity(0.32) }
                    if i <= 1 { return Color.primary.opacity(0.85) }
                    return Brand.accent.opacity(0.25 + 0.75 * amp)
                }()

                context.fill(
                    Path(roundedRect: rect, cornerRadius: barW * 0.5),
                    with: .color(color)
                )
            }
        }
        .background(Color(uiColor: .secondarySystemFill).opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - Live 8D Spatial Orbit Radar Preview

private struct Spatial8DOrbitPreview: View {
    let pan: Double // -1 (L) ... +1 (R)
    let isActive: Bool

    var body: some View {
        HStack(spacing: 16) {
            Text("L")
                .font(.caption.weight(.bold))
                .foregroundStyle(isActive && pan < -0.25 ? Brand.accent : Color.secondary)
                .frame(width: 18)

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let cx = w * 0.5
                let cy = h * 0.5
                let rx = min(w * 0.44, 96)
                let ry = min(h * 0.36, 30)

                // Map pan (-1...1) along elliptical soundstage
                let clampedPan = min(1, max(-1, pan))
                let dotX = cx + CGFloat(clampedPan) * rx
                let depthCos = sqrt(max(0, 1 - clampedPan * clampedPan))
                let dotY = cy - CGFloat(depthCos) * ry * 0.65

                ZStack {
                    Ellipse()
                        .strokeBorder(
                            isActive ? Brand.accent.opacity(0.35) : Color.secondary.opacity(0.22),
                            style: StrokeStyle(lineWidth: 1.25, dash: [4, 4])
                        )
                        .frame(width: rx * 2, height: ry * 2)

                    Image(systemName: "headphones")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(isActive ? Color.primary : Color.secondary)

                    Circle()
                        .fill(isActive ? Brand.accent.opacity(0.22) : Color.clear)
                        .frame(width: 24, height: 24)
                        .position(x: dotX, y: dotY)

                    Circle()
                        .fill(isActive ? Brand.accent : Color.secondary.opacity(0.5))
                        .frame(width: 11, height: 11)
                        .shadow(color: isActive ? Brand.accent.opacity(0.6) : .clear, radius: 5)
                        .position(x: dotX, y: dotY)
                }
            }

            Text("R")
                .font(.caption.weight(.bold))
                .foregroundStyle(isActive && pan > 0.25 ? Brand.accent : Color.secondary)
                .frame(width: 18)
        }
        .padding(.horizontal, 12)
        .background(Color(uiColor: .secondarySystemFill).opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - Interactive Vertical EQ Band Slider

private struct VerticalEQSlider: View {
    let label: String
    @Binding var value: Float // -12...12
    let isEnabled: Bool

    var body: some View {
        VStack(spacing: 6) {
            Text(String(format: "%+.0f", value))
                .font(.system(size: 9, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(isEnabled && abs(value) > 0.4 ? Brand.accent : Color.secondary)
                .frame(height: 12)

            GeometryReader { geo in
                let h = max(1, geo.size.height)
                let normalized = CGFloat((value + 12.0) / 24.0) // 0...1
                let thumbY = h * (1.0 - normalized)
                let centerY = h * 0.5

                ZStack {
                    Capsule(style: .continuous)
                        .fill(Color(uiColor: .systemGray5))
                        .frame(width: 4)

                    // Center 0dB tick
                    Rectangle()
                        .fill(Color.secondary.opacity(0.35))
                        .frame(width: 10, height: 1)
                        .position(x: geo.size.width * 0.5, y: centerY)

                    // Active fill from 0dB center to thumb
                    Capsule(style: .continuous)
                        .fill(isEnabled ? Brand.accent : Color.secondary.opacity(0.45))
                        .frame(width: 4, height: max(2, abs(thumbY - centerY)))
                        .position(x: geo.size.width * 0.5, y: (thumbY + centerY) * 0.5)

                    // Thumb knob
                    Circle()
                        .fill(Color.white)
                        .frame(width: 14, height: 14)
                        .shadow(color: Color.black.opacity(0.22), radius: 2.5, y: 1)
                        .overlay(
                            Circle()
                                .strokeBorder(isEnabled ? Brand.accent.opacity(0.45) : Color.secondary.opacity(0.3), lineWidth: 1)
                        )
                        .position(x: geo.size.width * 0.5, y: min(h - 7, max(7, thumbY)))
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let clampedY = min(h, max(0, drag.location.y))
                            let pct = 1.0 - (clampedY / h)
                            let newGain = Float((pct * 24.0) - 12.0)
                            let snapped = (newGain * 2.0).rounded() / 2.0
                            value = abs(snapped) < 0.4 ? 0 : snapped
                        }
                )
            }

            Text(label)
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
    }
}
