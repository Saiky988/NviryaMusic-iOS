import SwiftUI

struct PlayerStudioView: View {
    @EnvironmentObject private var theme: PlayerThemeStore
    @EnvironmentObject private var player: AudioPlayerManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                playerThemeSection

                if theme.playerStyle == .flagship {
                    flagshipCustomizationSection
                } else if theme.playerStyle == .ipod {
                    ipodFinishSection
                } else if theme.playerStyle == .bedside {
                    bedsideClockSection
                }

                lyricsSyncSection
                playbackPolishSection
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(NviryaPalette.canvas)
            .navigationTitle("Player Studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Brand.accent)
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .tint(Brand.accent)
    }

    // MARK: - 1. Player Theme Picker (Flagship / iPod Classic / Bedside Clock)

    private var playerThemeSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(PlayerStyleMode.allCases) { mode in
                        let selected = theme.playerStyle == mode
                        Button {
                            Haptics.light()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                theme.playerStyle = mode
                            }
                        } label: {
                            VStack(spacing: 8) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(selected ? Brand.accent : Color(uiColor: .secondarySystemFill))
                                        .frame(width: 84, height: 56)

                                    Image(systemName: mode.icon)
                                        .font(.title3.weight(.semibold))
                                        .foregroundStyle(selected ? Color.white : Color.primary)
                                }

                                Text(mode.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? Brand.accent : Color.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            .frame(width: 84)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)
            }
            .padding(.vertical, 6)
        } header: {
            Text("Player Theme")
        } footer: {
            Text(theme.playerStyle.subtitle)
        }
    }

    // MARK: - 2. Flagship Cover, Background & Seekbar

    private var flagshipCustomizationSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("Cover Style")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)

                HStack(spacing: 8) {
                    ForEach(PlayerCoverMode.allCases) { mode in
                        let selected = theme.coverMode == mode
                        Button {
                            Haptics.light()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                theme.coverMode = mode
                            }
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: mode.icon)
                                    .font(.body.weight(.semibold))
                                Text(mode.title)
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .foregroundStyle(selected ? Color.white : Color.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                selected ? Brand.accent : Color(uiColor: .secondarySystemFill),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.vertical, 4)

            Picker("Background", selection: $theme.backgroundMode) {
                ForEach(PlayerBackgroundMode.allCases) { bg in
                    Text(bg.title).tag(bg)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Seekbar Style")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)

                Picker("Seekbar Style", selection: $theme.seekBarStyle) {
                    ForEach(SeekBarVisualStyle.allCases) { sb in
                        Text(sb.title).tag(sb)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(.vertical, 4)
        } header: {
            Text("Flagship Appearance")
        }
    }

    // MARK: - 3. iPod Finish

    private var ipodFinishSection: some View {
        Section {
            Picker("Chassis Finish", selection: $theme.ipodFinish) {
                ForEach(IpodFinish.allCases) { finish in
                    Text(finish.title).tag(finish)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } header: {
            Text("iPod Classic Finish")
        } footer: {
            Text("Rotate around the Click Wheel to scrub playback. Press center to switch between Now Playing, Lyrics, and Up Next.")
        }
    }

    // MARK: - 4. Bedside Clock Face

    private var bedsideClockSection: some View {
        Section {
            Picker("Clock Face", selection: $theme.bedsideClock) {
                ForEach(BedsideClockStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Bedside Clock Face")
        } footer: {
            Text("Pure black OLED canvas with tap-to-cycle clock faces and Night Dim mode.")
        }
    }

    // MARK: - 5. Synced Lyrics Timing Offset

    private var currentOffset: Double {
        theme.lyricsOffset(for: player.currentTrack?.id)
    }

    private var lyricsSyncSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(player.currentTrack != nil ? "Current Song Offset" : "Global Lyrics Offset")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Text(String(format: "%+.1fs", currentOffset))
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(abs(currentOffset) > 0.05 ? Brand.accent : Color.secondary)
                }

                Slider(
                    value: Binding(
                        get: { currentOffset },
                        set: { newVal in
                            theme.setLyricsOffset(newVal, for: player.currentTrack?.id)
                        }
                    ),
                    in: -5.0...5.0,
                    step: 0.1
                )
                .tint(Brand.accent)

                HStack {
                    Button("-0.2s") {
                        Haptics.light()
                        theme.setLyricsOffset(currentOffset - 0.2, for: player.currentTrack?.id)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Spacer()

                    Button("Reset 0.0s") {
                        Haptics.light()
                        theme.setLyricsOffset(0, for: player.currentTrack?.id)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(abs(currentOffset) < 0.05)

                    Spacer()

                    Button("+0.2s") {
                        Haptics.light()
                        theme.setLyricsOffset(currentOffset + 0.2, for: player.currentTrack?.id)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Synced Lyrics Timing")
        } footer: {
            Text("Shift synced lyrics earlier (-) or later (+) if a track's timestamps drift.")
        }
    }

    // MARK: - 6. Playback Polish

    private var playbackPolishSection: some View {
        Section {
            Toggle(isOn: $theme.transportFadeEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Smooth Play / Pause Fade")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                    Text("Gently ramp volume when starting or pausing playback")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(Brand.accent)
        } header: {
            Text("Playback")
        }
    }
}
