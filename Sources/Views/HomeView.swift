import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var settings: AppSettings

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
                        .padding(24)
                        .frame(maxWidth: .infinity)
                        .liquidGlassCard(cornerRadius: 20)
                        .padding(.horizontal, 16)
                        .padding(.top, 40)
                    } else {
                        ForEach(sections) { section in
                            sectionView(section)
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, player.currentTrack != nil ? 108 : 28)
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("Explore")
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
                    }
                }
                .padding(14)
                .liquidGlassCard(cornerRadius: 18)
                .padding(.horizontal, 16)
            }
        }
    }

    private func trackCard(track: Track, queue: [Track]) -> some View {
        let isCurrent = player.currentTrack?.id == track.id
        return Button {
            player.play(track: track, inQueue: queue)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .bottomTrailing) {
                    ArtworkImageView(url: track.highResArtworkURL, size: 148, cornerRadius: 12)
                        .shadow(color: .black.opacity(0.14), radius: 7, y: 3)

                    if isCurrent {
                        ZStack {
                            Circle()
                                .fill(settings.accentTint.color)
                                .frame(width: 30, height: 30)
                            LiveEqualizerView(
                                isPlaying: player.isPlaying,
                                color: .white,
                                barWidth: 2.2,
                                maxHeight: 12
                            )
                        }
                        .padding(8)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isCurrent ? settings.accentTint.color : Color.primary)
                        .lineLimit(1)

                    Text(track.artist)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(10)
            .frame(width: 168, alignment: .leading)
            .liquidGlassCard(cornerRadius: 16, ultraThin: true)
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
                Haptics.medium()
                library.toggleFavorite(track)
            } label: {
                Label(
                    library.isFavorite(track) ? "Remove from Favorites" : "Favorite",
                    systemImage: library.isFavorite(track) ? "heart.slash" : "heart"
                )
            }

            if !library.playlists.isEmpty {
                Menu {
                    ForEach(library.playlists) { playlist in
                        Button {
                            Haptics.light()
                            library.addTrack(track, toPlaylist: playlist.id)
                        } label: {
                            Label(playlist.name, systemImage: "music.note.list")
                        }
                    }
                } label: {
                    Label("Add to Playlist", systemImage: "plus.square.on.square")
                }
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
