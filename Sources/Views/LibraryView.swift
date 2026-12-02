import PhotosUI
import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var downloads: DownloadManager

    @State private var showNewPlaylistAlert: Bool = false
    @State private var newPlaylistName: String = ""
    @State private var showAccountSheet: Bool = false
    @State private var showInlineNavTitle: Bool = false
    @State private var exportItem: ExportItem?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 14) {
                        Text("Library")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Color.primary)
                        Spacer()
                        Button {
                            newPlaylistName = ""
                            showNewPlaylistAlert = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(Brand.accent)
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)

                        AccountAvatarButton {
                            showAccountSheet = true
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 44)
                    .padding(.bottom, 10)
                    .background(
                        GeometryReader { geo in
                            Color.clear
                                .onChange(of: geo.frame(in: .named("libraryScroll")).minY) { y in
                                    let shouldShow = y < -34
                                    if shouldShow != showInlineNavTitle {
                                        showInlineNavTitle = shouldShow
                                    }
                                }
                        }
                    )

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

                        Divider().padding(.leading, 56)

                        NavigationLink {
                            DownloadedTracksView()
                        } label: {
                            categoryRow(
                                title: "Downloaded",
                                icon: "arrow.down.circle",
                                trailingText: downloads.downloadedTracks.isEmpty ? nil : "\(downloads.downloadedTracks.count)"
                            )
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

                                    TrackDownloadMenuItems(track: track) { url in
                                        exportItem = ExportItem(url: url)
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
                .padding(.bottom, player.currentTrack != nil ? 86 : 24)
            }
            .coordinateSpace(name: "libraryScroll")
            .overlay(alignment: .top) {
                FloatingGlassHeaderBar(title: "Library", isVisible: showInlineNavTitle)
            }
            .background(Color(uiColor: .systemBackground))
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAccountSheet) {
                AccountView()
            }
            .sheet(item: $exportItem) { item in
                ShareSheet(activityItems: [item.url])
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

    private func categoryRow(title: String, icon: String, trailingText: String? = nil) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Brand.accent)
                .frame(width: 26, alignment: .center)

            Text(title)
                .font(.title3)
                .foregroundStyle(Color.primary)

            Spacer()

            if let trailingText {
                Text(trailingText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

// MARK: - Reusable Playlist Cover (Custom Photo or First Track Artwork)

struct PlaylistCoverView: View {
    let playlist: Playlist
    let size: CGFloat
    let cornerRadius: CGFloat

    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        if let customImage = library.playlistCoverImage(for: playlist) {
            Image(uiImage: customImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else if let first = playlist.tracks.first {
            ArtworkImageView(
                candidates: first.highResArtworkCandidates,
                size: size,
                cornerRadius: cornerRadius
            )
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemFill))
                Image(systemName: "music.note.list")
                    .font(.system(size: size * 0.34, weight: .light))
                    .foregroundStyle(.secondary)
            }
            .frame(width: size, height: size)
        }
    }
}

// MARK: - Saved Albums View (Direct Destination NavigationLink — Zero Stack Bounce)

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
                            NavigationLink {
                                AlbumDetailView(
                                    browseId: album.id,
                                    initialTitle: album.title,
                                    initialThumbnailURL: album.thumbnailURL
                                )
                            } label: {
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
                    .padding(.bottom, player.currentTrack != nil ? 86 : 24)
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
                            NavigationLink {
                                ArtistDetailView(
                                    browseId: artistId,
                                    initialName: entry.name,
                                    initialThumbnailURL: entry.tracks.first?.thumbnailURL
                                )
                            } label: {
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
                            .frame(height: 80)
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
                    .frame(height: 80)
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
                            .frame(height: 80)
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

// MARK: - Playlists List & Apple Music Playlist Detail View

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
                                PlaylistCoverView(playlist: playlist, size: 54, cornerRadius: 9)
                                    .shadow(color: Color.black.opacity(0.08), radius: 3, y: 1)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(playlist.name)
                                        .font(.body.weight(.medium))
                                        .lineLimit(1)
                                    Text("\(playlist.tracks.count) \(playlist.tracks.count == 1 ? "song" : "songs")")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }
                    .onDelete { offsets in
                        library.deletePlaylists(at: offsets)
                    }

                    if player.currentTrack != nil {
                        Color.clear
                            .frame(height: 80)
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
    @EnvironmentObject private var downloads: DownloadManager
    @Environment(\.dismiss) private var dismiss

    @State private var showRenameAlert: Bool = false
    @State private var renameText: String = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var exportItem: ExportItem?

    private var playlist: Playlist? {
        library.playlists.first { $0.id == playlistId }
    }

    var body: some View {
        Group {
            if let playlist {
                ScrollView {
                    VStack(spacing: 0) {
                        playlistHeroHeader(playlist)
                            .padding(.top, 12)
                            .padding(.bottom, 22)

                        if playlist.tracks.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "music.note")
                                    .font(.system(size: 32, weight: .light))
                                    .foregroundStyle(.secondary)
                                Text("No Songs Yet")
                                    .font(.headline)
                                Text("Use the ... menu on any song to add it to this playlist.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 36)
                            }
                            .padding(.top, 28)
                        } else {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(playlist.tracks.enumerated()), id: \.element.id) { idx, track in
                                    TrackRowView(track: track) {
                                        player.play(track: track, inQueue: playlist.tracks)
                                    }
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 8)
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
                                        TrackDownloadMenuItems(track: track) { url in
                                            exportItem = ExportItem(url: url)
                                        }
                                        Button(role: .destructive) {
                                            Haptics.light()
                                            library.removeTrack(trackId: track.id, fromPlaylist: playlist.id)
                                        } label: {
                                            Label("Remove from Playlist", systemImage: "trash")
                                        }
                                    }

                                    if idx < playlist.tracks.count - 1 {
                                        Divider().padding(.leading, 80)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.bottom, player.currentTrack != nil ? 86 : 24)
                }
                .background(Color(uiColor: .systemBackground))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            if !playlist.tracks.isEmpty {
                                let allDownloaded = playlist.tracks.allSatisfy { downloads.isDownloaded($0.id) }
                                Button {
                                    downloads.downloadAll(tracks: playlist.tracks)
                                } label: {
                                    Label(
                                        allDownloaded ? "All Songs Downloaded" : "Download Playlist",
                                        systemImage: allDownloaded ? "arrow.down.circle.fill" : "arrow.down.circle"
                                    )
                                }
                                .disabled(allDownloaded)
                            }

                            Button {
                                renameText = playlist.name
                                showRenameAlert = true
                            } label: {
                                Label("Rename Playlist", systemImage: "pencil")
                            }

                            if playlist.customCoverFilename != nil {
                                Button {
                                    Haptics.light()
                                    library.removePlaylistCover(id: playlist.id)
                                } label: {
                                    Label("Reset Cover Photo", systemImage: "arrow.counterclockwise")
                                }
                            }

                            Divider()

                            Button(role: .destructive) {
                                Haptics.medium()
                                library.deletePlaylist(id: playlist.id)
                                dismiss()
                            } label: {
                                Label("Delete Playlist", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.title3)
                                .foregroundStyle(Brand.accent)
                        }
                    }
                }
                .alert("Rename Playlist", isPresented: $showRenameAlert) {
                    TextField("Playlist name", text: $renameText)
                    Button("Save") {
                        library.renamePlaylist(id: playlist.id, newName: renameText)
                    }
                    Button("Cancel", role: .cancel) {}
                }
                .onChange(of: selectedPhotoItem) { newItem in
                    guard let newItem else { return }
                    Task {
                        if let data = try? await newItem.loadTransferable(type: Data.self) {
                            library.setPlaylistCover(id: playlist.id, imageData: data)
                            Haptics.light()
                        }
                        selectedPhotoItem = nil
                    }
                }
                .sheet(item: $exportItem) { item in
                    ShareSheet(activityItems: [item.url])
                }
            } else {
                Text("Playlist removed")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func playlistHeroHeader(_ playlist: Playlist) -> some View {
        VStack(spacing: 14) {
            PhotosPicker(selection: $selectedPhotoItem, matching: .images, photoLibrary: .shared()) {
                ZStack(alignment: .bottomTrailing) {
                    PlaylistCoverView(playlist: playlist, size: 224, cornerRadius: 14)
                        .shadow(color: Color.black.opacity(0.20), radius: 16, y: 8)

                    Image(systemName: "camera.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 34, height: 34)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.75)
                        )
                        .padding(10)
                }
            }
            .buttonStyle(.plain)

            VStack(spacing: 4) {
                Text(playlist.name)
                    .font(.title2.bold())
                    .foregroundStyle(Color.primary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Text("\(playlist.tracks.count) \(playlist.tracks.count == 1 ? "song" : "songs")")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let first = playlist.tracks.first {
                HStack(spacing: 12) {
                    Button {
                        player.play(track: first, inQueue: playlist.tracks)
                    } label: {
                        Label("Play", systemImage: "play.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Brand.accent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(
                                Color(uiColor: .secondarySystemFill),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)

                    Button {
                        let shuffled = playlist.tracks.shuffled()
                        if let pick = shuffled.first {
                            player.play(track: pick, inQueue: shuffled)
                        }
                    } label: {
                        Label("Shuffle", systemImage: "shuffle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Brand.accent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(
                                Color(uiColor: .secondarySystemFill),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
            }
        }
    }
}

// MARK: - Downloaded Offline Tracks View

private struct DownloadedTracksView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var downloads: DownloadManager

    @State private var showClearConfirm: Bool = false

    private var tracks: [Track] {
        downloads.downloadedTracks.map(\.track)
    }

    var body: some View {
        Group {
            if downloads.downloadedTracks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 38, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("No Downloaded Songs")
                        .font(.headline)
                    Text("Tap ... on any song and choose Download to save it for offline listening.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    Section {
                        HStack(spacing: 12) {
                            Button {
                                if let first = tracks.first {
                                    player.play(track: first, inQueue: tracks)
                                }
                            } label: {
                                Label("Play", systemImage: "play.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Brand.accent)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(
                                        Color(uiColor: .secondarySystemFill),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)

                            Button {
                                let shuffled = tracks.shuffled()
                                if let pick = shuffled.first {
                                    player.play(track: pick, inQueue: shuffled)
                                }
                            } label: {
                                Label("Shuffle", systemImage: "shuffle")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Brand.accent)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(
                                        Color(uiColor: .secondarySystemFill),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 4)
                        .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
                        .listRowSeparator(.hidden)
                    } header: {
                        Text("\(downloads.downloadedTracks.count) \(downloads.downloadedTracks.count == 1 ? "song" : "songs") · \(downloads.formattedTotalStorage)")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    ForEach(downloads.downloadedTracks) { item in
                        TrackRowView(track: item.track) {
                            player.play(track: item.track, inQueue: tracks)
                        }
                        .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 16))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Haptics.light()
                                downloads.removeDownload(trackId: item.id)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }

                    if player.currentTrack != nil {
                        Color.clear
                            .frame(height: 80)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
            }
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("Downloaded")
        .toolbar {
            if !downloads.downloadedTracks.isEmpty {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Clear") {
                        showClearConfirm = true
                    }
                    .foregroundStyle(.red)
                }
            }
        }
        .alert("Remove All Downloads?", isPresented: $showClearConfirm) {
            Button("Remove All", role: .destructive) {
                Haptics.medium()
                downloads.removeAllDownloads()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This deletes all downloaded audio files (\(downloads.formattedTotalStorage)) from this device.")
        }
    }
}
