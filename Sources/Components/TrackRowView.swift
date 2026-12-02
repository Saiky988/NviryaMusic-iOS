import SwiftUI

struct TrackRowView: View {
    let track: Track
    let rank: Int?
    let onTap: () -> Void
    let onGoToAlbum: ((String, String, String?) -> Void)?
    let onGoToArtist: ((String, String, String?) -> Void)?

    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var downloads: DownloadManager

    @State private var exportItem: ExportItem?

    init(
        track: Track,
        rank: Int? = nil,
        onTap: @escaping () -> Void,
        onGoToAlbum: ((String, String, String?) -> Void)? = nil,
        onGoToArtist: ((String, String, String?) -> Void)? = nil
    ) {
        self.track = track
        self.rank = rank
        self.onTap = onTap
        self.onGoToAlbum = onGoToAlbum
        self.onGoToArtist = onGoToArtist
    }

    private var isCurrent: Bool {
        player.currentTrack?.id == track.id
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                if let rank {
                    Text("\(rank)")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(rank <= 3 ? Brand.accent : Color.secondary)
                        .frame(width: 24, alignment: .center)
                }

                ZStack {
                    ArtworkImageView(candidates: track.highResArtworkCandidates, size: 48, cornerRadius: 8)
                    if isCurrent {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.black.opacity(0.42))
                            .frame(width: 48, height: 48)
                        Image(systemName: player.isPlaying ? "waveform" : "pause.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.body.weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? Brand.accent : Color.primary)
                        .lineLimit(1)

                    HStack(spacing: 4) {
                        Text(track.artist)
                            .lineLimit(1)
                        if let album = track.album, !album.isEmpty {
                            Text("·")
                            Text(album)
                                .lineLimit(1)
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                downloadStatusBadge

                Menu {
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

                    if let albumId = track.albumId, let onGoToAlbum {
                        Button {
                            onGoToAlbum(albumId, track.album ?? track.title, track.thumbnailURL)
                        } label: {
                            Label("Go to Album", systemImage: "square.stack")
                        }
                    }

                    if let artistId = track.artistId, let onGoToArtist {
                        Button {
                            onGoToArtist(artistId, track.artist, track.thumbnailURL)
                        } label: {
                            Label("Go to Artist", systemImage: "music.mic")
                        }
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
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(item: $exportItem) { item in
            ShareSheet(activityItems: [item.url])
        }
    }

    @ViewBuilder
    private var downloadStatusBadge: some View {
        let state = downloads.state(for: track.id)
        if state.isActive {
            ProgressView()
                .controlSize(.mini)
        } else if downloads.isDownloaded(track.id) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.caption)
                .foregroundStyle(Brand.accent)
        }
    }
}
