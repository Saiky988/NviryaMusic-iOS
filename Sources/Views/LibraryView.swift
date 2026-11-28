import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore

    @State private var showNewPlaylistAlert: Bool = false
    @State private var newPlaylistName: String = ""

    private let gridColumns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(spacing: 0) {
                        NavigationLink {
                            PlaylistsListView()
                        } label: {
                            categoryRow(title: "Playlists", icon: "music.note.list")
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 56)

                        NavigationLink {
                            LibraryArtistsView()
                        } label: {
                            categoryRow(title: "Artists", icon: "music.mic")
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 56)

                        NavigationLink {
                            SavedAlbumsView()
                        } label: {
                            categoryRow(title: "Albums", icon: "square.stack")
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 56)

                        NavigationLink {
                            TrackCollectionView(title: "Favorites", kind: .favorites)
                        } label: {
                            categoryRow(title: "Favorites", icon: "star")
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 56)

                        NavigationLink {
                            TrackCollectionView(title: "Recently Played", kind: .recentlyPlayed)
                        } label: {
                            categoryRow(title: "Recently Played", icon: "clock")
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 20)
                    }

                    HStack {
                        Text("Recently Played")
                            .font(.title2.bold())
                        Spacer()
                        if !library.recentlyPlayed.isEmpty {
                            Button("Clear") {
                                Haptics.light()
                                library.clearRecentlyPlayed()
                            }
                            .font(.subheadline)
                            .foregroundStyle(Brand.accent)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 14)

                    if library.recentlyPlayed.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "music.note")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("Start listening to build your library")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 48)
                    } else {
                        LazyVGrid(columns: gridColumns, spacing: 20) {
                            ForEach(Array(library.recentlyPlayed.prefix(16))) { track in
                                Button {
                                    player.play(track: track, inQueue: library.recentlyPlayed)
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        GeometryReader { geo in
                                            ArtworkImageView(
                                                candidates: track.highResArtworkCandidates,
                                                size: geo.size.width,
                                                cornerRadius: 10
                                            )
                                            .shadow(color: Color.black.opacity(0.08), radius: 5, y: 2)
                                        }
                                        .aspectRatio(1, contentMode: .fit)

                                        Text(track.title)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(player.currentTrack?.id == track.id ? Brand.accent : Color.primary)
                                            .lineLimit(1)

                                        Text(track.artist)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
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

                                    Button(role: .destructive) {
                                        Haptics.light()
                                        library.removeFromRecentlyPlayed(track)
                                    } label: {
                                        Label("Remove from Recently Played", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
                .padding(.bottom, 24)
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .navigationDestination(for: BrowseDestination.self) { dest in
                BrowseDestinationView(destination: dest)
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        newPlaylistName = ""
                        showNewPlaylistAlert = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .alert("New Playlist", isPresented: $showNewPlaylistAlert) {
                TextField("Playlist name", text: $newPlaylistName)
                Button("Create") {
                    library.createPlaylist(name: newPlaylistName)
                    Haptics.light()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func categoryRow(title: String, icon: String) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Brand.accent)
                .frame(width: 26, alignment: .center)

            Text(title)
                .font(.title3)
                .foregroundStyle(Color.primary)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

// MARK: - Saved Albums View

private struct SavedAlbumsView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerManager

    private let gridColumns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        Group {
            if library.savedAlbums.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "square.stack")
                        .font(.system(size: 38, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("No Saved Albums")
                        .font(.headline)
                    Text("Tap the + button on any album or playlist to save it here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: gridColumns, spacing: 20) {
                        ForEach(library.savedAlbums) { album in
                            NavigationLink(
                                value: BrowseDestination.album(
                                    browseId: album.id,
                                    title: album.title,
                                    thumbnailURL: album.thumbnailURL
                                )
                            ) {
                                VStack(alignment: .leading, spacing: 6) {
                                    GeometryReader { geo in
                                        ArtworkImageView(
                                            candidates: album.artworkCandidates,
                                            size: geo.size.width,
                                            cornerRadius: 10
                                        )
                                        .shadow(color: Color.black.opacity(0.08), radius: 5, y: 2)
                                    }
                                    .aspectRatio(1, contentMode: .fit)

                                    Text(album.title)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(Color.primary)
                                        .lineLimit(1)

                                    Text(album.artist.isEmpty ? (album.isPlaylist ? "Playlist" : "Album") : album.artist)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) {
                                    Haptics.light()
                                    library.toggleSavedAlbum(album)
                                } label: {
                                    Label("Remove from Library", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("Albums")
    }
}

// MARK: - Library Artists View

private struct LibraryArtistsView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerManager

    var body: some View {
        let artists = library.uniqueArtists

        Group {
            if artists.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "music.mic")
                        .font(.system(size: 38, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("No Artists Yet")
                        .font(.headline)
                    Text("Artists from songs you play or favorite will appear here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(artists, id: \.name) { entry in
                        if let artistId = entry.artistId {
                            NavigationLink(
                                value: BrowseDestination.artist(
                                    browseId: artistId,
                                    name: entry.name,
                                    thumbnailURL: entry.tracks.first?.thumbnailURL
                                )
                            ) {
                                artistRow(entry)
                            }
                        } else {
                            NavigationLink {
                                LocalArtistSongsView(artistName: entry.name, tracks: entry.tracks)
                            } label: {
                                artistRow(entry)
                            }
                        }
                    }

                    if player.currentTrack != nil {
                        Color.clear
                            .frame(height: 16)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
            }
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("Artists")
    }

    private func artistRow(_ entry: (name: String, artistId: String?, tracks: [Track])) -> some View {
        HStack(spacing: 12) {
            ArtworkImageView(
                candidates: entry.tracks.first?.highResArtworkCandidates ?? [],
                size: 46,
                cornerRadius: 23
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text("\(entry.tracks.count) \(entry.tracks.count == 1 ? "song" : "songs")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct LocalArtistSongsView: View {
    let artistName: String
    let tracks: [Track]
    @EnvironmentObject private var player: AudioPlayerManager

    var body: some View {
        List {
            ForEach(tracks) { track in
                TrackRowView(track: track) {
                    player.play(track: track, inQueue: tracks)
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 16))
            }
            if player.currentTrack != nil {
                Color.clear
                    .frame(height: 16)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .navigationTitle(artistName)
    }
}

// MARK: - Track Collection (Favorites / Recently Played)

private struct TrackCollectionView: View {
    enum Kind {
        case favorites
        case recentlyPlayed
    }

    let title: String
    let kind: Kind

    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore

    private var tracks: [Track] {
        switch kind {
        case .favorites: return library.favorites
        case .recentlyPlayed: return library.recentlyPlayed
        }
    }

    var body: some View {
        Group {
            if tracks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: kind == .favorites ? "star" : "clock")
                        .font(.system(size: 38, weight: .light))
                        .foregroundStyle(.secondary)
                    Text(kind == .favorites ? "No Favorites Yet" : "Nothing Played Yet")
                        .font(.headline)
                    Text(kind == .favorites ? "Tap the star on any song to save it here." : "Songs you listen to will appear here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(tracks) { track in
                        TrackRowView(track: track) {
                            player.play(track: track, inQueue: tracks)
                        }
                        .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 16))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Haptics.light()
                                switch kind {
                                case .favorites:
                                    library.toggleFavorite(track)
                                case .recentlyPlayed:
                                    library.removeFromRecentlyPlayed(track)
                                }
                            } label: {
                                Label(
                                    kind == .favorites ? "Unfavorite" : "Remove",
                                    systemImage: kind == .favorites ? "star.slash" : "trash"
                                )
                            }
                        }
                    }

                    if player.currentTrack != nil {
                        Color.clear
                            .frame(height: 16)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
            }
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle(title)
        .toolbar {
            if kind == .recentlyPlayed && !tracks.isEmpty {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Clear") {
                        Haptics.light()
                        library.clearRecentlyPlayed()
                    }
                }
            }
        }
    }
}

// MARK: - Playlists

private struct PlaylistsListView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerManager

    @State private var showNewPlaylistAlert: Bool = false
    @State private var newPlaylistName: String = ""

    var body: some View {
        Group {
            if library.playlists.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 38, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("No Playlists")
                        .font(.headline)
                    Button("New Playlist") {
                        newPlaylistName = ""
                        showNewPlaylistAlert = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Brand.accent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(library.playlists) { playlist in
                        NavigationLink {
                            PlaylistDetailView(playlistId: playlist.id)
                        } label: {
                            HStack(spacing: 12) {
                                ArtworkImageView(
                                    candidates: playlist.tracks.first?.highResArtworkCandidates ?? [],
                                    size: 52,
                                    cornerRadius: 8
                                )
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(playlist.name)
                                        .font(.body.weight(.medium))
                                        .lineLimit(1)
                                    Text("\(playlist.tracks.count) \(playlist.tracks.count == 1 ? "song" : "songs")")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .onDelete { offsets in
                        library.deletePlaylists(at: offsets)
                    }

                    if player.currentTrack != nil {
                        Color.clear
                            .frame(height: 16)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
            }
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("Playlists")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    newPlaylistName = ""
                    showNewPlaylistAlert = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .alert("New Playlist", isPresented: $showNewPlaylistAlert) {
            TextField("Playlist name", text: $newPlaylistName)
            Button("Create") {
                library.createPlaylist(name: newPlaylistName)
                Haptics.light()
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

struct PlaylistDetailView: View {
    let playlistId: UUID

    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerManager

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
                                candidates: playlist.tracks.first?.highResArtworkCandidates ?? [],
                                size: 74,
                                cornerRadius: 10
                            )
                            VStack(alignment: .leading, spacing: 6) {
                                Text(playlist.name)
                                    .font(.title3.bold())
                                Text("\(playlist.tracks.count) \(playlist.tracks.count == 1 ? "song" : "songs")")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)

                                if let first = playlist.tracks.first {
                                    Button {
                                        player.play(track: first, inQueue: playlist.tracks)
                                    } label: {
                                        Label("Play", systemImage: "play.fill")
                                            .font(.subheadline.weight(.semibold))
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(Brand.accent)
                                    .controlSize(.small)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }

                    Section {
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
                                .frame(height: 16)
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
