import SwiftUI

struct LibraryView: View {
    @Binding var selectedThemeRaw: String
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore

    @State private var showClearAlert: Bool = false
    @State private var cacheClearedNotice: Bool = false

    var body: some View {
        NavigationStack {
            List {
                Section("Favorites") {
                    if library.favorites.isEmpty {
                        HStack(spacing: 10) {
                            Image(systemName: "heart")
                                .foregroundStyle(.secondary)
                            Text("Songs you favorite appear here")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    } else {
                        ForEach(library.favorites) { track in
                            TrackRowView(track: track) {
                                player.play(track: track, inQueue: library.favorites)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    library.toggleFavorite(track)
                                } label: {
                                    Label("Unfavorite", systemImage: "heart.slash")
                                }
                            }
                        }
                    }
                }

                Section("Recently Played") {
                    if library.recentlyPlayed.isEmpty {
                        HStack(spacing: 10) {
                            Image(systemName: "clock")
                                .foregroundStyle(.secondary)
                            Text("No listening history yet")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    } else {
                        ForEach(Array(library.recentlyPlayed.prefix(20))) { track in
                            TrackRowView(track: track) {
                                player.play(track: track, inQueue: library.recentlyPlayed)
                            }
                        }
                    }
                }

                Section("Appearance & Storage") {
                    Picker("Theme", selection: $selectedThemeRaw) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.label).tag(theme.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.vertical, 4)

                    Button {
                        ImageCache.shared.clear()
                        Task {
                            await InnerTubeService.shared.clearCaches()
                            await LyricsService.shared.clearCache()
                        }
                        cacheClearedNotice = true
                    } label: {
                        HStack {
                            Label("Clear Stream & Artwork Cache", systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            if cacheClearedNotice {
                                Text("Cleared")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Button(role: .destructive) {
                        showClearAlert = true
                    } label: {
                        Label("Clear Listening & Search History", systemImage: "trash")
                    }
                }

                if player.currentTrack != nil {
                    Section {
                        Color.clear
                            .frame(height: 76)
                            .listRowBackground(Color.clear)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Library")
            .alert("Clear History?", isPresented: $showClearAlert) {
                Button("Clear", role: .destructive) {
                    library.clearHistory()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears your recently played tracks and search history. Favorites are kept.")
            }
        }
    }
}
