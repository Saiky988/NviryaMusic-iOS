import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore

    @State private var sections: [HomeSection] = []
    @State private var isLoading: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    if !library.recentlyPlayed.isEmpty {
                        shelf(
                            title: "Recently Played",
                            tracks: Array(library.recentlyPlayed.prefix(12)),
                            isRecentShelf: true
                        )
                    }

                    if isLoading && sections.isEmpty {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.top, 90)
                    } else if let errorMessage, sections.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("Unable to Connect")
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
                        .padding(.horizontal, 32)
                        .padding(.top, 80)
                    } else {
                        ForEach(sections) { section in
                            if section.tracks.count >= 5 {
                                shelf(title: section.title, tracks: section.tracks, isRecentShelf: false)
                            } else {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text(section.title)
                                        .font(.title2.bold())
                                        .padding(.horizontal, 20)

                                    VStack(spacing: 10) {
                                        ForEach(section.tracks) { track in
                                            TrackRowView(track: track) {
                                                player.play(track: track, inQueue: section.tracks)
                                            }
                                            .padding(.horizontal, 20)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, player.currentTrack != nil ? 114 : 28)
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("Home")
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

    private func shelf(title: String, tracks: [Track], isRecentShelf: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title2.bold())
                .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(tracks) { track in
                        artworkTile(track: track, queue: tracks, isRecentShelf: isRecentShelf)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    private func artworkTile(track: Track, queue: [Track], isRecentShelf: Bool) -> some View {
        let isCurrent = player.currentTrack?.id == track.id
        return Button {
            player.play(track: track, inQueue: queue)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ArtworkImageView(candidates: track.highResArtworkCandidates, size: 162, cornerRadius: 10)
                    .shadow(color: Color.black.opacity(0.08), radius: 5, y: 2)

                Text(track.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(isCurrent ? Brand.accent : Color.primary)
                    .lineLimit(1)

                Text(track.artist)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 162, alignment: .leading)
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
                    library.isFavorite(track) ? "Undo Favorite" : "Favorite",
                    systemImage: library.isFavorite(track) ? "star.slash" : "star"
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

            if isRecentShelf {
                Button(role: .destructive) {
                    Haptics.light()
                    library.removeFromRecentlyPlayed(track)
                } label: {
                    Label("Remove from Recently Played", systemImage: "trash")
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
