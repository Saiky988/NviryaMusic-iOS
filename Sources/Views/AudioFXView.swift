import SwiftUI

struct AudioFXView: View {
    @EnvironmentObject private var fx: AudioFXManager
    @EnvironmentObject private var player: AudioPlayerManager
    @Environment(\.dismiss) private var dismiss

    private let quickGridColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    hardwareAndQualityHeader
                    quickModeCardsSection
                    vibeModeSection
                    equalizerSection
                    reverbSection
                    spatial8DSection
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 34)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Sound & Effects")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Reset") {
                        fx.resetAll()
                    }
                    .foregroundStyle(Brand.accent)
                    .disabled(!fx.hasActiveEffects)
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
                fx.refreshOutputRoute()
            }
        }
        .tint(Brand.accent)
    }

    // MARK: - Live Hardware Output Route & Codec Quality Pill

    private var hardwareAndQualityHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: fx.outputRouteIcon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Brand.accent)
                Text(fx.outputRouteName)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule(style: .continuous))
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
            )

            Spacer()

            if let quality = player.audioQualityLabel {
                Text(quality)
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(Brand.accent.opacity(0.14), in: Capsule(style: .continuous))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Brand.accent.opacity(0.28), lineWidth: 0.75)
                    )
            }
        }
    }

    // MARK: - Quick Mode Cards

    private var quickModeCardsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Quick Modes")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)

            LazyVGrid(columns: quickGridColumns, spacing: 10) {
                ForEach(QuickFXCard.allCases) { card in
                    let active = isQuickCardActive(card)
                    Button {
                        fx.applyQuickCard(card)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: card.icon)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(active ? Color.white : Brand.accent)
                                .frame(width: 28)

                            Text(card.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(active ? Color.white : Color.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)

                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 54)
                        .background(
                            active
                                ? AnyShapeStyle(Brand.accent)
                                : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground)),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.primary.opacity(active ? 0 : 0.07), lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func isQuickCardActive(_ card: QuickFXCard) -> Bool {
        switch card {
        case .normal: return !fx.hasActiveEffects
        case .bassBoost: return fx.eqEnabled && fx.eqPreset == .bassBoost
        case .slowedReverb: return fx.vibeMode == .slowedReverb
        case .spatial8D: return fx.spatial8DEnabled
        }
    }

    // MARK: - One-Tap Vibe Modes

    private var vibeModeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Vibe Mode")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)

            HStack(spacing: 8) {
                ForEach(AudioVibeMode.allCases) { mode in
                    let selected = fx.vibeMode == mode
                    Button {
                        fx.applyVibeMode(mode)
                    } label: {
                        VStack(spacing: 3) {
                            Text(mode.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(selected ? Color.white : Color.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text(mode.subtitle)
                                .font(.caption2)
                                .foregroundStyle(selected ? Color.white.opacity(0.82) : Color.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 6)
                        .background(
                            selected
                                ? AnyShapeStyle(Brand.accent)
                                : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground)),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 10-Band Graphic Equalizer

    private var equalizerSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("10-Band Equalizer")
                        .font(.headline)
                    Text(fx.eqEnabled ? fx.eqPreset.title : "Off")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: $fx.eqEnabled)
                    .labelsHidden()
                    .tint(Brand.accent)
            }

            // Preset Pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(EQPreset.allCases.filter { $0 != .custom }) { preset in
                        let isSelected = fx.eqEnabled && fx.eqPreset == preset
                        Button {
                            fx.selectEQPreset(preset)
                        } label: {
                            Text(preset.shortTitle)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isSelected ? Color.white : Color.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    isSelected ? Brand.accent : Color(uiColor: .secondarySystemFill),
                                    in: Capsule(style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 10 Interactive Vertical Sliders
            HStack(spacing: 4) {
                ForEach(0..<10, id: \.self) { index in
                    VerticalEQBandSlider(
                        label: AudioFXManager.bandLabels[index],
                        gain: fx.eqBands[index],
                        isEnabled: fx.eqEnabled
                    ) { newGain in
                        fx.setBand(index, gain: newGain)
                    }
                }
            }
            .frame(height: 184)
            .padding(.top, 4)
        }
        .padding(16)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }

    // MARK: - Reverb Section

    private var reverbSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Reverb")
                        .font(.headline)
                    Text(fx.reverbEnabled ? "\(fx.reverbPreset.title) · \(Int(fx.reverbMix))%" : "Off")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: $fx.reverbEnabled)
                    .labelsHidden()
                    .tint(Brand.accent)
            }

            if fx.reverbEnabled {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(ReverbRoomPreset.allCases) { preset in
                            let selected = fx.reverbPreset == preset
                            Button {
                                Haptics.selection()
                                fx.reverbPreset = preset
                            } label: {
                                Text(preset.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? Color.white : Color.primary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        selected ? Brand.accent : Color(uiColor: .secondarySystemFill),
                                        in: Capsule(style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Wet / Dry Mix")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(fx.reverbMix))%")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(Color.primary)
                    }
                    Slider(value: $fx.reverbMix, in: 0...65, step: 1)
                        .tint(Brand.accent)
                }
            }
        }
        .padding(16)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }

    // MARK: - 8D Spatial Audio Section

    private var spatial8DSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("8D Spatial Audio")
                        .font(.headline)
                    Text(fx.spatial8DEnabled ? String(format: "Rotating every %.1fs (Best with headphones)", fx.spatial8DSpeed) : "Off")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: $fx.spatial8DEnabled)
                    .labelsHidden()
                    .tint(Brand.accent)
            }

            if fx.spatial8DEnabled {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Rotation Speed")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(String(format: "%.1fs / cycle", fx.spatial8DSpeed))
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(Color.primary)
                    }
                    Slider(value: $fx.spatial8DSpeed, in: 4...16, step: 0.5)
                        .tint(Brand.accent)
                }
            }
        }
        .padding(16)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }
}

// MARK: - Custom Interactive Vertical EQ Band Slider

private struct VerticalEQBandSlider: View {
    let label: String
    let gain: Float
    let isEnabled: Bool
    let onChange: (Float) -> Void

    var body: some View {
        VStack(spacing: 6) {
            Text(gain >= 0 ? String(format: "+%.0f", gain) : String(format: "%.0f", gain))
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(isEnabled && abs(gain) > 0.4 ? Brand.accent : Color.secondary)
                .frame(height: 12)

            GeometryReader { geo in
                let h = max(geo.size.height, 1)
                let normalized = CGFloat((gain + 12.0) / 24.0) // 0 at bottom (-12), 1 at top (+12)
                let thumbY = (1.0 - normalized) * h
                let centerY = h * 0.5

                ZStack {
                    // Track background
                    Capsule(style: .continuous)
                        .fill(Color(uiColor: .tertiarySystemFill))
                        .frame(width: 5)

                    // Zero dB tick
                    Rectangle()
                        .fill(Color.primary.opacity(0.18))
                        .frame(width: 12, height: 1)
                        .position(x: geo.size.width * 0.5, y: centerY)

                    // Active fill from center (0 dB) to thumb
                    Capsule(style: .continuous)
                        .fill(isEnabled ? Brand.accent : Color.secondary.opacity(0.45))
                        .frame(width: 5, height: max(2, abs(thumbY - centerY)))
                        .position(x: geo.size.width * 0.5, y: (thumbY + centerY) * 0.5)

                    // Thumb knob
                    Circle()
                        .fill(Color.white)
                        .frame(width: 16, height: 16)
                        .shadow(color: Color.black.opacity(0.22), radius: 3, y: 1)
                        .overlay(
                            Circle()
                                .strokeBorder(isEnabled ? Brand.accent : Color.secondary.opacity(0.35), lineWidth: 2)
                        )
                        .position(x: geo.size.width * 0.5, y: min(max(thumbY, 8), h - 8))
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let pct = 1.0 - min(max(value.location.y / h, 0), 1)
                            let rawGain = Float(pct * 24.0 - 12.0)
                            let snapped = (rawGain * 2.0).rounded() / 2.0
                            onChange(snapped)
                        }
                )
            }
            .frame(maxWidth: .infinity)

            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}
