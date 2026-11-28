import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var settings: AppSettings

    @State private var showNewPlaylistAlert: Bool = false
    @State private var newPlaylistName: String = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        summaryPill(
                            title: "Favorites",
                            count: library.favorites.count,
                            icon: "heart.fill",
                            color: settings.accentTint.color
                        )
                        summaryPill(
                            title: "Playlists",
                            count: library.playlists.count,
                            icon: "music.note.list",
                            color: .primary
                        )
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    .listRowBackground(Color.clear)
                }

                Section {
                    if library.playlists.isEmpty {
                        Button {
                            newPlaylistName = ""
                            showNewPlaylistAlert = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(settings.accentTint.color)
                                Text("Create your first playlist")
                                    .foregroundStyle(.primary)
                            }
                            .padding(.vertical, 4)
                        }
                    } else {
                        ForEach(library.playlists) { playlist in
                            NavigationLink {
                                PlaylistDetailView(playlistId: playlist.id)
                            } label: {
                                HStack(spacing: 12) {
                                    ArtworkImageView(
                                        url: playlist.tracks.first?.highResArtworkURL,
                                        size: 46,
                                        cornerRadius: 9
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(playlist.name)
                                            .font(.body.weight(.semibold))
                                            .lineLimit(1)
                                        Text("\(playlist.tracks.count) \(playlist.tracks.count == 1 ? "song" : "songs")")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .onDelete { offsets in
                            library.deletePlaylists(at: offsets)
                        }
                    }
                } header: {
                    HStack {
                        Text("Playlists")
                        Spacer()
                        Button {
                            newPlaylistName = ""
                            showNewPlaylistAlert = true
                        } label: {
                            Label("New", systemImage: "plus")
                                .font(.caption.weight(.semibold))
                        }
                    }
                }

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

                if player.currentTrack != nil {
                    Section {
                        Color.clear
                            .frame(height: 88)
                            .listRowBackground(Color.clear)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Library")
            .alert("New Playlist", isPresented: $showNewPlaylistAlert) {
                TextField("Playlist name", text: $newPlaylistName)
                Button("Create") {
                    library.createPlaylist(name: newPlaylistName)
                    Haptics.light()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Enter a name for your new local playlist.")
            }
        }
    }

    private func summaryPill(title: String, count: Int, icon: String, color: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(count)")
                    .font(.headline.monospacedDigit())
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .liquidGlassCard(cornerRadius: 16, ultraThin: true)
    }
}

struct PlaylistDetailView: View {
    let playlistId: UUID

    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var settings: AppSettings

    @State private var showRenameAlert: Bool = false
    @State private var renameText: String = ""

    private var playlist: Playlist? {
        library.playlists.first { $0.id == playlistId }
    }

    var body: some View {
        Group {
            if let playlist {
                List {
                    Section {
                        HStack(spacing: 14) {
                            ArtworkImageView(
                                url: playlist.tracks.first?.highResArtworkURL,
                                size: 72,
                                cornerRadius: 12
                            )
                            VStack(alignment: .leading, spacing: 6) {
                                Text(playlist.name)
                                    .font(.title3.bold())
                                Text("\(playlist.tracks.count) \(playlist.tracks.count == 1 ? "track" : "tracks")")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)

                                if let first = playlist.tracks.first {
                                    Button {
                                        player.play(track: first, inQueue: playlist.tracks)
                                    } label: {
                                        Label("Play All", systemImage: "play.fill")
                                            .font(.subheadline.weight(.semibold))
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(settings.accentTint.color)
                                    .controlSize(.small)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }

                    Section("Tracks") {
                        if playlist.tracks.isEmpty {
                            Text("Add tracks using the menu on any song.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(playlist.tracks) { track in
                                TrackRowView(track: track) {
                                    player.play(track: track, inQueue: playlist.tracks)
                                }
                            }
                            .onDelete { offsets in
                                library.removeTracks(at: offsets, fromPlaylist: playlist.id)
                            }
                            .onMove { source, destination in
                                library.moveTracks(from: source, to: destination, inPlaylist: playlist.id)
                            }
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
                .navigationTitle(playlist.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItemGroup(placement: .navigationBarTrailing) {
                        Button {
                            renameText = playlist.name
                            showRenameAlert = true
                        } label: {
                            Image(systemName: "pencil")
                        }
                        EditButton()
                    }
                }
                .alert("Rename Playlist", isPresented: $showRenameAlert) {
                    TextField("Playlist name", text: $renameText)
                    Button("Save") {
                        library.renamePlaylist(id: playlist.id, newName: renameText)
                    }
                    Button("Cancel", role: .cancel) {}
                }
            } else {
                Text("Playlist removed")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
