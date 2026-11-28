import SwiftUI

struct HomeView: View {
    @Binding var selectedThemeRaw: String
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore

    @State private var sections: [HomeSection] = []
    @State private var isLoading: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 26) {
                    if !library.recentlyPlayed.isEmpty {
                        recentShelf
                    }

                    if isLoading && sections.isEmpty {
                        VStack(spacing: 12) {
                            ProgressView()
                            Text("Loading recommendations...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                    } else if let errorMessage, sections.isEmpty {
                        VStack(spacing: 14) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("Unable to load Explore feed")
                                .font(.headline)
                            Text(errorMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button("Try Again") {
                                Task { await loadHome(force: true) }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 28)
                        .padding(.top, 70)
                    } else {
                        ForEach(sections) { section in
                            sectionView(section)
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, player.currentTrack != nil ? 92 : 24)
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("Explore")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Picker("Appearance", selection: $selectedThemeRaw) {
                            ForEach(AppTheme.allCases) { theme in
                                Text(theme.label).tag(theme.rawValue)
                            }
                        }
                    } label: {
                        Image(systemName: "circle.lefthalf.filled")
                    }
                    .accessibilityLabel("Appearance")
                }
            }
            .refreshable {
                await loadHome(force: true)
            }
            .task {
                if sections.isEmpty {
                    await loadHome(force: false)
                }
            }
        }
    }

    private var recentShelf: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recently Played")
                .font(.title3.bold())
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(Array(library.recentlyPlayed.prefix(12))) { track in
                        trackCard(track: track, queue: Array(library.recentlyPlayed.prefix(25)))
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    @ViewBuilder
    private func sectionView(_ section: HomeSection) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(section.title)
                .font(.title3.bold())
                .padding(.horizontal, 16)

            if section.tracks.count >= 6 {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 14) {
                        ForEach(section.tracks) { track in
                            trackCard(track: track, queue: section.tracks)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            } else {
                VStack(spacing: 10) {
                    ForEach(section.tracks) { track in
                        TrackRowView(track: track) {
                            player.play(track: track, inQueue: section.tracks)
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }

    private func trackCard(track: Track, queue: [Track]) -> some View {
        Button {
            player.play(track: track, inQueue: queue)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    ArtworkImageView(url: track.highResArtworkURL, size: 150, cornerRadius: 12)
                        .shadow(color: .black.opacity(0.12), radius: 6, y: 3)

                    if player.currentTrack?.id == track.id {
                        Image(systemName: player.isPlaying ? "waveform.circle.fill" : "pause.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.white, Color.accentColor)
                            .padding(8)
                    }
                }

                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(track.artist)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 150, alignment: .leading)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                player.playNext(track)
            } label: {
                Label("Play Next", systemImage: "text.insert")
            }

            Button {
                player.appendToQueue(track)
            } label: {
                Label("Add to Queue", systemImage: "text.append")
            }

            Button {
                library.toggleFavorite(track)
            } label: {
                Label(
                    library.isFavorite(track) ? "Remove from Favorites" : "Favorite",
                    systemImage: library.isFavorite(track) ? "heart.slash" : "heart"
                )
            }
        }
    }

    private func loadHome(force: Bool) async {
        guard !isLoading || force else { return }
        isLoading = true
        errorMessage = nil
        do {
            let loaded = try await InnerTubeService.shared.fetchHomeSections()
            sections = loaded
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
