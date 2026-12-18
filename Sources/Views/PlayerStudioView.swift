import SwiftUI

struct PlayerStudioView: View {
    @EnvironmentObject private var theme: PlayerThemeStore
    @EnvironmentObject private var player: AudioPlayerManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                playerThemeSection
                lyricsStyleSection

                if theme.playerStyle == .flagship {
                    flagshipCustomizationSection
                } else if theme.playerStyle == .ipod {
                    ipodFinishSection
                } else if theme.playerStyle == .bedside {
                    bedsideClockSection
                }

                lyricsOptionsSection
                lyricsSyncSection
                playbackPolishSection
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .navigationTitle("Now Playing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.white)
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .tint(Color.white)
    }

    // MARK: - 1. All 9 Mochy Player Themes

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
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(selected ? Color.white : NviryaPalette.iconCircle)
                                        .frame(width: 84, height: 56)

                                    Image(systemName: mode.icon)
                                        .font(.title3.weight(.semibold))
                                        .foregroundStyle(selected ? Color.black : Color.white)
                                }

                                Text(mode.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? Color.white : NviryaPalette.inkSecondary)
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
            Text("Player Style")
        } footer: {
            Text(theme.playerStyle.subtitle)
        }
        .listRowBackground(NviryaPalette.surface)
    }

    // MARK: - 2. All 5 Mochy Lyrics Animation Styles

    private var lyricsStyleSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(LyricsAnimationMode.allCases) { style in
                        let selected = theme.lyricsStyle == style
                        Button {
                            Haptics.selection()
                            theme.lyricsStyle = style
                        } label: {
                            Text(style.title)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(selected ? Color.black : Color.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(
                                    selected ? Color.white : NviryaPalette.iconCircle,
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text("Lyrics Animation Style")
        } footer: {
            Text(theme.lyricsStyle.subtitle)
        }
        .listRowBackground(NviryaPalette.surface)
    }

    // MARK: - 3. Flagship Cover, Background & Seekbar

    private var flagshipCustomizationSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("Cover Style")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)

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
                            .foregroundStyle(selected ? Color.black : Color.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                selected ? Color.white : NviryaPalette.iconCircle,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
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
                    .foregroundStyle(Color.white)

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
        .listRowBackground(NviryaPalette.surface)
    }

    // MARK: - 4. iPod Finish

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
        .listRowBackground(NviryaPalette.surface)
    }

    // MARK: - 5. Bedside Clock Face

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
        .listRowBackground(NviryaPalette.surface)
    }

    // MARK: - 6. Lyrics & Visualizer Options

    private var lyricsOptionsSection: some View {
        Section {
            Toggle(isOn: $theme.beatVisualizerEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Live Beat Visualizer Arc")
                        .font(.subheadline.weight(.semibold))
                    Text("Reactive spectrum bars around the Cover Ring rim")
                        .font(.caption)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
            }

            Toggle(isOn: $theme.lyricsCentered) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Center-Aligned Lyrics")
                        .font(.subheadline.weight(.semibold))
                    Text("Center synced lyrics instead of left-aligning")
                        .font(.caption)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
            }

            Toggle(isOn: $theme.lyricsInterludeDots) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Instrumental Interlude Dots")
                        .font(.subheadline.weight(.semibold))
                    Text("Show animated dots during instrumental pauses")
                        .font(.caption)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Lyrics Font Scale")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(Int(theme.lyricsFontScale * 100))%")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
                Slider(value: $theme.lyricsFontScale, in: 0.8...1.3, step: 0.05)
            }
            .padding(.vertical, 4)
        } header: {
            Text("Lyrics & Visualizer")
        }
        .listRowBackground(NviryaPalette.surface)
    }

    // MARK: - 7. Synced Lyrics Timing Offset

    private var currentOffset: Double {
        theme.lyricsOffset(for: player.currentTrack?.id)
    }

    private var lyricsSyncSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(player.currentTrack != nil ? "Current Song Offset" : "Global Lyrics Offset")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(String(format: "%+.1fs", currentOffset))
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(Color.white)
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
        .listRowBackground(NviryaPalette.surface)
    }

    // MARK: - 8. Playback Polish

    private var playbackPolishSection: some View {
        Section {
            Toggle(isOn: $theme.transportFadeEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Smooth Play / Pause Fade")
                        .font(.subheadline.weight(.semibold))
                    Text("Subtle volume ramp when starting or pausing")
                        .font(.caption)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
            }
        } header: {
            Text("Playback Polish")
        }
        .listRowBackground(NviryaPalette.surface)
    }
}
