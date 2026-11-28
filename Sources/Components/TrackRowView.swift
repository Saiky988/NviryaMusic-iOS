import SwiftUI

struct TrackRowView: View {
    let track: Track
    let onTap: () -> Void

    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var settings: AppSettings

    private var isCurrent: Bool {
        player.currentTrack?.id == track.id
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ZStack {
                    ArtworkImageView(url: track.highResArtworkURL, size: 50, cornerRadius: 9)
                    if isCurrent {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.black.opacity(0.45))
                            .frame(width: 50, height: 50)
                        LiveEqualizerView(
                            isPlaying: player.isPlaying,
                            color: .white,
                            barWidth: 3,
                            maxHeight: 16
                        )
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title)
                        .font(.body.weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? settings.accentTint.color : Color.primary)
                        .lineLimit(1)

                    Text(track.artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if !track.formattedDuration.isEmpty {
                    Text(track.formattedDuration)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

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
    }
}
