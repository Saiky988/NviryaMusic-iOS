import SwiftUI

struct MiniPlayerBar: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        if let track = player.currentTrack {
            HStack(spacing: 12) {
                ArtworkImageView(candidates: track.highResArtworkCandidates, size: 40, cornerRadius: 7)
                    .shadow(color: Color.black.opacity(0.14), radius: 4, y: 2)

                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    player.togglePlayPause()
                } label: {
                    Group {
                        if player.isBuffering {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.title3)
                        }
                    }
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)

                Button {
                    player.nextTrack()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.body)
                        .foregroundStyle(.primary)
                        .frame(width: 34, height: 36)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(0.13), radius: 14, y: 4)
            .padding(.horizontal, 12)
            .offset(y: min(0, dragOffset * 0.35))
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .onTapGesture {
                Haptics.light()
                player.isShowingNowPlaying = true
            }
            .gesture(
                DragGesture(minimumDistance: 14)
                    .onChanged { value in
                        if value.translation.height < 0 {
                            dragOffset = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if value.translation.height < -24 {
                            Haptics.light()
                            player.isShowingNowPlaying = true
                        }
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            dragOffset = 0
                        }
                    }
            )
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
