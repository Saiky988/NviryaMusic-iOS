import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore

    @State private var artworkCacheBytes: Int = 0
    @State private var streamCacheBytes: Int = 0
    @State private var libraryBytes: Int = 0

    @State private var showResetHistoryAlert: Bool = false
    @State private var showExporter: Bool = false
    @State private var showImporter: Bool = false
    @State private var exportDocument: LibraryBackupDocument?
    @State private var statusBanner: String?

    var body: some View {
        NavigationStack {
            List {
                if let statusBanner {
                    Section {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(settings.accentTint.color)
                            Text(statusBanner)
                                .font(.subheadline)
                        }
                    }
                }

                // MARK: - Playback & Audio Engine
                Section("Playback & Audio") {
                    Picker("Audio Quality", selection: $settings.audioQuality) {
                        ForEach(AudioQuality.allCases) { quality in
                            Text(quality.label).tag(quality)
                        }
                    }

                    Picker("Playback Speed", selection: Binding(
                        get: { player.playbackRate },
                        set: { player.setPlaybackRate($0) }
                    )) {
                        ForEach(AudioPlayerManager.supportedRates, id: \.self) { rate in
                            Text(String(format: "%.2gx", rate)).tag(rate)
                        }
                    }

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
                        HStack {
                            Label("Sleep Timer", systemImage: "moon.zzz")
                                .foregroundStyle(.primary)
                            Spacer()
                            if let remaining = player.sleepTimerRemaining {
                                Text(Track.formatTime(remaining))
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(settings.accentTint.color)
                            } else {
                                Text(player.sleepTimerOption.label)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                // MARK: - Appearance & Visual FX
                Section("Appearance & Visual Effects") {
                    Picker("Theme", selection: $settings.theme) {
                        ForEach(AppTheme.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.vertical, 4)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Accent Tint")
                            .font(.subheadline)
                        HStack(spacing: 14) {
                            ForEach(AccentTint.allCases) { tint in
                                Button {
                                    Haptics.selection()
                                    settings.accentTint = tint
                                } label: {
                                    ZStack {
                                        Circle()
                                            .fill(tint.color)
                                            .frame(width: 30, height: 30)
                                        if settings.accentTint == tint {
                                            Circle()
                                                .strokeBorder(Color.white, lineWidth: 2.5)
                                                .frame(width: 24, height: 24)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(tint.label)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    Toggle(isOn: $settings.dynamicArtworkGlow) {
                        Label("Dynamic Artwork Glow", systemImage: "sparkles")
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label("Glass Blur Intensity", systemImage: "drop.halffull")
                            Spacer()
                            Text("\(Int(settings.glassBlurIntensity * 100))%")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $settings.glassBlurIntensity, in: 0.5...1.4, step: 0.05)
                    }

                    Toggle(isOn: $settings.lyricsBlurInactive) {
                        Label("Blur Inactive Lyrics", systemImage: "text.bubble")
                    }

                    Toggle(isOn: $settings.hapticsEnabled) {
                        Label("Haptic Feedback", systemImage: "iphone.radiowaves.left.and.right")
                    }
                }

                // MARK: - Lyrics Preferences
                Section("Lyrics Preferences") {
                    Picker("Font Size", selection: $settings.lyricsFontSize) {
                        ForEach(LyricsFontSize.allCases) { size in
                            Text(size.label).tag(size)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.vertical, 4)

                    ForEach(Array(settings.lyricsProviderOrder.enumerated()), id: \.element.id) { index, provider in
                        HStack(spacing: 12) {
                            Toggle(isOn: Binding(
                                get: { settings.isProviderEnabled(provider) },
                                set: { enabled in
                                    settings.setProvider(provider, enabled: enabled)
                                    player.reloadLyrics()
                                }
                            )) {
                                Text("\(index + 1). \(provider.label)")
                                    .font(.subheadline.weight(.medium))
                            }
                            .tint(settings.accentTint.color)

                            if index > 0 {
                                Button {
                                    Haptics.selection()
                                    settings.moveLyricsProviders(from: IndexSet(integer: index), to: index - 1)
                                    player.reloadLyrics()
                                } label: {
                                    Image(systemName: "arrow.up.circle")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Move \(provider.label) up")
                            }
                        }
                    }
                }

                // MARK: - Storage & JSON Backup
                Section("Storage & Backup") {
                    HStack {
                        Label("Artwork Cache", systemImage: "photo.stack")
                        Spacer()
                        Text(formatBytes(artworkCacheBytes))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Label("Stream & API Cache", systemImage: "waveform.path")
                        Spacer()
                        Text(formatBytes(streamCacheBytes))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Label("Library Database", systemImage: "internaldrive")
                        Spacer()
                        Text(formatBytes(libraryBytes))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        Haptics.light()
                        ImageCache.shared.clear()
                        refreshMetrics()
                        showStatus("Artwork cache cleared.")
                    } label: {
                        Label("Clear Artwork Cache", systemImage: "trash.circle")
                    }

                    Button {
                        Haptics.light()
                        Task {
                            await InnerTubeService.shared.clearCaches()
                            await LyricsService.shared.clearCache()
                            refreshMetrics()
                            showStatus("Stream and lyrics cache cleared.")
                        }
                    } label: {
                        Label("Clear Stream & Lyrics Cache", systemImage: "arrow.triangle.2.circlepath")
                    }

                    Button {
                        do {
                            let data = try library.makeBackupData()
                            exportDocument = LibraryBackupDocument(data: data)
                            showExporter = true
                        } catch {
                            showStatus("Export failed: \(error.localizedDescription)")
                        }
                    } label: {
                        Label("Export Library Backup (.json)", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        showImporter = true
                    } label: {
                        Label("Import Library Backup (.json)", systemImage: "square.and.arrow.down")
                    }

                    Button(role: .destructive) {
                        showResetHistoryAlert = true
                    } label: {
                        Label("Reset Listening & Search History", systemImage: "trash")
                    }
                }

                if player.currentTrack != nil {
                    Section {
                        Color.clear
                            .frame(height: 88)
                            .listRowBackground(Color.clear)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Settings")
            .onAppear {
                refreshMetrics()
            }
            .alert("Reset History?", isPresented: $showResetHistoryAlert) {
                Button("Reset", role: .destructive) {
                    library.clearHistory()
                    refreshMetrics()
                    showStatus("Listening and search history reset.")
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Clears recently played tracks and search queries. Favorites and playlists are kept.")
            }
            .fileExporter(
                isPresented: $showExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: "NviryaMusic-Backup"
            ) { result in
                switch result {
                case .success:
                    showStatus("Library backup exported.")
                case .failure(let err):
                    showStatus("Export failed: \(err.localizedDescription)")
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json]
            ) { result in
                switch result {
                case .success(let url):
                    let granted = url.startAccessingSecurityScopedResource()
                    defer { if granted { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        let added = try library.importBackupData(data)
                        refreshMetrics()
                        showStatus("Imported backup (\(added) items added).")
                    } catch {
                        showStatus("Import failed: \(error.localizedDescription)")
                    }
                case .failure(let err):
                    showStatus("Import failed: \(err.localizedDescription)")
                }
            }
        }
    }

    private func refreshMetrics() {
        artworkCacheBytes = ImageCache.shared.totalUsageBytes
        libraryBytes = library.storageFileBytes
        Task {
            let apiBytes = await InnerTubeService.shared.cacheMetricsBytes()
            await MainActor.run {
                streamCacheBytes = apiBytes
            }
        }
    }

    private func showStatus(_ message: String) {
        withAnimation(.easeInOut(duration: 0.2)) {
            statusBanner = message
        }
    }

    private func formatBytes(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}
