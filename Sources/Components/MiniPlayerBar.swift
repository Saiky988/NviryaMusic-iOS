import SwiftUI

struct MiniPlayerBar: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var settings: AppSettings

    @State private var dragOffset: CGFloat = 0

    private var progress: Double {
        guard player.duration > 0 else { return 0 }
        return min(max(player.currentTime / player.duration, 0), 1)
    }

    var body: some View {
        if let track = player.currentTrack {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    ZStack {
                        ArtworkImageView(url: track.highResArtworkURL, size: 42, cornerRadius: 9)
                            .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                        if player.isPlaying {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.black.opacity(0.28))
                                .frame(width: 42, height: 42)
                            LiveEqualizerView(isPlaying: true, color: .white, barWidth: 2.5, maxHeight: 13)
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        Text(track.artist)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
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
                        .frame(width: 36, height: 36)
                        .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)

                    Button {
                        player.nextTrack()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.body)
                            .frame(width: 32, height: 36)
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(Color.primary.opacity(0.08))
                        Rectangle()
                            .fill(settings.accentTint.color)
                            .frame(width: geo.size.width * progress)
                            .animation(.linear(duration: 0.2), value: progress)
                    }
                }
                .frame(height: 2.5)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .liquidGlassCard(cornerRadius: 18, ultraThin: true)
            .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
            .offset(y: min(0, dragOffset * 0.4))
            .contentShape(Rectangle())
            .onTapGesture {
                Haptics.light()
                player.isShowingNowPlaying = true
            }
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { value in
                        if value.translation.height < 0 {
                            dragOffset = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if value.translation.height < -28 {
                            Haptics.light()
                            player.isShowingNowPlaying = true
                        }
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            dragOffset = 0
                        }
                    }
            )
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
