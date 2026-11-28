import SwiftUI

struct NowPlayingSheet: View {
    private enum PanelMode {
        case artwork
        case lyrics
        case queue
    }

    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    @State private var panelMode: PanelMode = .artwork
    @State private var scrubValue: Double = 0
    @State private var isDraggingSlider: Bool = false

    var body: some View {
        ZStack {
            backdropLayer

            VStack(spacing: 0) {
                topBar
                    .padding(.top, 12)
                    .padding(.horizontal, 20)

                Group {
                    switch panelMode {
                    case .artwork:
                        artworkPanel
                    case .lyrics:
                        lyricsPanel
                    case .queue:
                        queuePanel
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let errorMessage = player.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(0.75), in: Capsule())
                        .padding(.bottom, 8)
                }

                scrubberSection
                    .padding(.horizontal, 24)

                transportSection
                    .padding(.horizontal, 24)
                    .padding(.top, 14)

                bottomModeBar
                    .padding(.horizontal, 28)
                    .padding(.top, 18)
                    .padding(.bottom, 22)
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: player.currentTime) { newTime in
            if !isDraggingSlider {
                scrubValue = newTime
            }
        }
        .onAppear {
            scrubValue = player.currentTime
        }
    }

    // MARK: - Dynamic Blurred Artwork Backdrop

    private var backdropLayer: some View {
        ZStack {
            Color(red: 0.08, green: 0.08, blue: 0.10)
                .ignoresSafeArea()

            if let url = player.currentTrack?.highResArtworkURL {
                ArtworkImageView(url: url, size: 520, cornerRadius: 0)
                    .scaledToFill()
                    .blur(radius: 75)
                    .saturation(1.35)
                    .opacity(0.55)
                    .ignoresSafeArea()
            }

            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(0.35)
                .ignoresSafeArea()

            Color.black.opacity(0.32)
                .ignoresSafeArea()
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            if panelMode != .artwork, let track = player.currentTrack {
                VStack(spacing: 2) {
                    Text(track.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
            }

            Spacer()

            if let track = player.currentTrack {
                Button {
                    library.toggleFavorite(track)
                } label: {
                    Image(systemName: library.isFavorite(track) ? "heart.fill" : "heart")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(library.isFavorite(track) ? Color.accentColor : .white.opacity(0.85))
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
            } else {
                Color.clear.frame(width: 34, height: 34)
            }
        }
    }

    // MARK: - Artwork Panel

    private var artworkPanel: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 10)

            ArtworkImageView(
                url: player.currentTrack?.highResArtworkURL,
                size: 310,
                cornerRadius: 16
            )
            .scaleEffect(player.isPlaying ? 1.0 : 0.92)
            .shadow(color: .black.opacity(0.45), radius: 28, y: 14)
            .animation(.spring(response: 0.45, dampingFraction: 0.78), value: player.isPlaying)

            Spacer(minLength: 10)

            if let track = player.currentTrack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(track.title)
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                        .lineLimit(2)

                    Text(track.artist)
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }
        }
    }

    // MARK: - Synced Lyrics Panel

    private var lyricsPanel: some View {
        Group {
            if player.isLoadingLyrics {
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(.white)
                    Text("Fetching synced lyrics...")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.75))
                }
            } else if let lyrics = player.lyrics, !lyrics.lines.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { index, line in
                                let isActive = lyrics.isSynced && player.activeLyricIndex == index
                                Button {
                                    if lyrics.isSynced {
                                        player.seek(to: line.time)
                                    }
                                } label: {
                                    Text(line.text)
                                        .font(.system(size: isActive ? 24 : 21, weight: isActive ? .bold : .semibold))
                                        .foregroundStyle(isActive ? .white : .white.opacity(lyrics.isSynced ? 0.42 : 0.85))
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .scaleEffect(isActive ? 1.02 : 1.0, anchor: .leading)
                                        .animation(.easeOut(duration: 0.2), value: isActive)
                                }
                                .buttonStyle(.plain)
                                .id(index)
                            }

                            Text("Source: \(lyrics.provider)")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.45))
                                .padding(.top, 12)
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 28)
                    }
                    .onChange(of: player.activeLyricIndex) { newIndex in
                        guard let newIndex else { return }
                        withAnimation(.easeInOut(duration: 0.35)) {
                            proxy.scrollTo(newIndex, anchor: .center)
                        }
                    }
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "quote.bubble")
                        .font(.system(size: 36))
                        .foregroundStyle(.white.opacity(0.55))
                    Text("No Lyrics Available")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Checked LRCLIB, SimpMusic, and Musixmatch.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        }
        .padding(.vertical, 10)
    }

    // MARK: - Queue Panel

    private var queuePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Up Next")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Text("\(player.queue.count) tracks")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 24)
            .padding(.top, 14)

            List {
                ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                    Button {
                        player.playQueueIndex(index)
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkImageView(url: track.highResArtworkURL, size: 44, cornerRadius: 7)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.title)
                                    .font(.subheadline.weight(index == player.currentIndex ? .bold : .regular))
                                    .foregroundStyle(index == player.currentIndex ? Color.accentColor : .white)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.65))
                                    .lineLimit(1)
                            }
                            Spacer()
                            if index == player.currentIndex {
                                Image(systemName: "waveform")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                }
                .onDelete { offsets in
                    player.removeFromQueue(at: offsets)
                }
                .onMove { source, destination in
                    player.moveQueue(from: source, to: destination)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    // MARK: - Scrubber & Transport

    private var scrubberSection: some View {
        let maxDuration = max(player.duration, 1)
        let displayedTime = isDraggingSlider ? scrubValue : player.currentTime

        return VStack(spacing: 6) {
            Slider(
                value: Binding(
                    get: { min(displayedTime, maxDuration) },
                    set: { newVal in scrubValue = newVal }
                ),
                in: 0...maxDuration,
                onEditingChanged: { editing in
                    isDraggingSlider = editing
                    if editing {
                        player.beginScrubbing()
                    } else {
                        player.endScrubbing(at: scrubValue)
                    }
                }
            )
            .tint(.white)

            HStack {
                Text(Track.formatTime(displayedTime))
                Spacer()
                Text("-\(Track.formatTime(max(0, maxDuration - displayedTime)))")
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.white.opacity(0.65))
        }
    }

    private var transportSection: some View {
        HStack(spacing: 34) {
            Button {
                player.toggleShuffle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(player.shuffleEnabled ? Color.accentColor : .white.opacity(0.65))
            }
            .buttonStyle(.plain)

            Button {
                player.previousTrack()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.title)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Button {
                player.togglePlayPause()
            } label: {
                ZStack {
                    Circle()
                        .fill(.white)
                        .frame(width: 64, height: 64)
                    if player.isBuffering {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title.weight(.bold))
                            .foregroundStyle(.black)
                            .offset(x: player.isPlaying ? 0 : 2)
                    }
                }
            }
            .buttonStyle(.plain)

            Button {
                player.nextTrack()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Button {
                player.cycleRepeatMode()
            } label: {
                Image(systemName: player.repeatMode.iconName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(player.repeatMode != .off ? Color.accentColor : .white.opacity(0.65))
            }
            .buttonStyle(.plain)
        }
    }

    private var bottomModeBar: some View {
        HStack(spacing: 48) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    panelMode = (panelMode == .lyrics) ? .artwork : .lyrics
                }
            } label: {
                Image(systemName: panelMode == .lyrics ? "quote.bubble.fill" : "quote.bubble")
                    .font(.title3)
                    .foregroundStyle(panelMode == .lyrics ? .white : .white.opacity(0.6))
                    .frame(width: 44, height: 36)
                    .background(
                        panelMode == .lyrics ? Color.white.opacity(0.18) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Lyrics")

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    panelMode = (panelMode == .queue) ? .artwork : .queue
                }
            } label: {
                Image(systemName: "list.bullet")
                    .font(.title3)
                    .foregroundStyle(panelMode == .queue ? .white : .white.opacity(0.6))
                    .frame(width: 44, height: 36)
                    .background(
                        panelMode == .queue ? Color.white.opacity(0.18) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Up Next Queue")
        }
    }
}
