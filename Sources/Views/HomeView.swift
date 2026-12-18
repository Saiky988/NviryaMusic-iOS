import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var theme: PlayerThemeStore

    @State private var sections: [BrowseSection] = []
    @State private var moodChips: [MoodChip] = []
    @State private var selectedMood: MoodChip?
    @State private var isLoading: Bool = false
    @State private var errorMessage: String?
    @State private var hasLoadedOnce: Bool = false
    @State private var navigationPath = NavigationPath()
    @State private var showAccountSheet: Bool = false

    // Mochy Gacha Hero state
    @State private var heroPage: Int = 0
    @State private var isRollingGacha: Bool = false
    @State private var gachaPreviewTrack: Track?

    private var gachaPool: [Track] {
        var pool: [Track] = []
        pool.append(contentsOf: library.recentlyPlayed)
        pool.append(contentsOf: library.favorites)
        for sec in sections {
            for item in sec.items {
                if let t = item.track {
                    pool.append(t)
                }
            }
        }
        var seen = Set<String>()
        return pool.filter { seen.insert($0.id).inserted }
    }

    private var activeHeroArtwork: [URL] {
        if let preview = gachaPreviewTrack {
            return preview.highResArtworkCandidates
        }
        if let first = gachaPool.first {
            return first.highResArtworkCandidates
        }
        return player.currentTrack?.highResArtworkCandidates ?? []
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            GeometryReader { geo in
                let isLandscape = geo.size.width > geo.size.height
                let safeTop = geo.safeAreaInsets.top

                ZStack(alignment: .top) {
                    Color.black.ignoresSafeArea()

                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 26) {
                            // 1:1 Mochy Full-Bleed Edge-to-Edge Hero Carousel (Zero Box Borders!)
                            mochyHeroCarousel(width: geo.size.width, safeTop: safeTop, isLandscape: isLandscape)

                            if !moodChips.isEmpty {
                                moodChipRow
                            }

                            if !library.recentlyPlayed.isEmpty && selectedMood == nil {
                                recentlyPlayedShelf
                            }

                            if isLoading && sections.isEmpty {
                                VStack(spacing: 12) {
                                    ProgressView()
                                        .tint(.white)
                                        .scaleEffect(1.05)
                                    Text("Loading your feed...")
                                        .font(.subheadline)
                                        .foregroundStyle(NviryaPalette.inkMuted)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 60)
                            } else if let err = errorMessage, sections.isEmpty {
                                VStack(spacing: 12) {
                                    Image(systemName: "wifi.slash")
                                        .font(.title)
                                        .foregroundStyle(NviryaPalette.inkMuted)
                                    Text(err)
                                        .font(.subheadline)
                                        .foregroundStyle(NviryaPalette.inkSecondary)
                                        .multilineTextAlignment(.center)
                                    Button("Try Again") {
                                        Task { await loadFeed(force: true) }
                                    }
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.black)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 9)
                                    .background(Color.white, in: Capsule())
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 50)
                                .padding(.horizontal, 32)
                            } else {
                                ForEach(sections) { section in
                                    homeSectionView(section)
                                }
                            }
                        }
                        .padding(.bottom, player.currentTrack != nil ? (isLandscape ? 124 : 152) : (isLandscape ? 72 : 96))
                    }
                    .ignoresSafeArea(edges: .top)
                    .refreshable {
                        await loadFeed(force: true)
                    }

                    // Minimal Floating Mochy Header (User's Real NviryaMark Left + Settings Avatar Right)
                    HStack {
                        NviryaMarkView(size: 30)
                        Spacer()
                        AccountAvatarButton {
                            showAccountSheet = true
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, max(safeTop, isLandscape ? 10 : 48) + 4)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: BrowseDestination.self) { dest in
                BrowseDestinationView(destination: dest)
            }
            .sheet(isPresented: $showAccountSheet) {
                AccountView()
            }
            .task {
                if !hasLoadedOnce {
                    hasLoadedOnce = true
                    await loadFeed(force: false)
                }
            }
        }
        .environment(\.colorScheme, .dark)
    }

    // MARK: - 1:1 Mochy Full-Bleed Hero Carousel (Gacha Random Plays + Speed Dial)

    private func mochyHeroCarousel(width: CGFloat, safeTop: CGFloat, isLandscape: Bool) -> some View {
        let heroHeight: CGFloat = isLandscape ? 236 : 368

        return ZStack(alignment: .bottom) {
            TabView(selection: $heroPage) {
                gachaHeroPage(width: width, height: heroHeight, safeTop: safeTop, isLandscape: isLandscape)
                    .tag(0)

                if !theme.speedDialTracks.isEmpty {
                    speedDialHeroPage(width: width, height: heroHeight, safeTop: safeTop, isLandscape: isLandscape)
                        .tag(1)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(width: width, height: heroHeight)

            // Minimal page dots when Speed Dial has pinned songs
            if !theme.speedDialTracks.isEmpty {
                HStack(spacing: 6) {
                    ForEach(0..<2, id: \.self) { idx in
                        Capsule()
                            .fill(heroPage == idx ? Color.white : Color.white.opacity(0.32))
                            .frame(width: heroPage == idx ? 16 : 6, height: 5)
                            .animation(.spring(response: 0.28, dampingFraction: 0.8), value: heroPage)
                    }
                }
                .padding(.bottom, 10)
            }
        }
    }

    private func gachaHeroPage(width: CGFloat, height: CGFloat, safeTop: CGFloat, isLandscape: Bool) -> some View {
        let rightCovers = Array(gachaPool.prefix(4))

        return ZStack(alignment: .bottomLeading) {
            // Full-bleed blurred ambient artwork fading seamlessly into pure black #000000
            ArtworkImageView(candidates: activeHeroArtwork, size: nil, cornerRadius: 0)
                .frame(width: width, height: height)
                .blur(radius: 36)
                .saturation(1.15)
                .overlay(
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.28),
                            Color.black.opacity(0.50),
                            Color.black.opacity(0.92),
                            Color.black
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipped()

            // Right-side stacked translucent cover tiles (exact Mochy Gacha visual)
            if !rightCovers.isEmpty {
                VStack(spacing: 10) {
                    ForEach(Array(rightCovers.prefix(2).enumerated()), id: \.offset) { idx, tr in
                        ArtworkImageView(
                            candidates: tr.highResArtworkCandidates,
                            size: isLandscape ? 92 : 136,
                            cornerRadius: 20
                        )
                        .opacity(isRollingGacha ? 0.92 : 0.72)
                        .scaleEffect(isRollingGacha ? (idx == 0 ? 1.04 : 0.96) : 1.0)
                        .animation(.easeInOut(duration: 0.16), value: gachaPreviewTrack?.id)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.trailing, -22)
                .padding(.top, max(safeTop, 28) + 12)
                .mask(
                    LinearGradient(
                        colors: [Color.black, Color.black, Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)
            }

            // Left-side Mochy Gacha Typography + Tilted Play Icon + Dice Pill Button
            VStack(alignment: .leading, spacing: isLandscape ? 8 : 12) {
                Spacer(minLength: max(safeTop, 36) + 32)

                // Soft tilted rounded play emblem (Mochy signature)
                Image(systemName: "play.fill")
                    .font(.system(size: isLandscape ? 36 : 48, weight: .bold))
                    .foregroundStyle(Color(red: 0.95, green: 0.49, blue: 0.51).opacity(0.92))
                    .rotationEffect(.degrees(-8))
                    .scaleEffect(isRollingGacha ? 1.12 : 1.0)
                    .animation(.spring(response: 0.30, dampingFraction: 0.65), value: isRollingGacha)
                    .padding(.bottom, isLandscape ? 2 : 8)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Gacha here!")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.white.opacity(0.76))

                    Text("Random plays")
                        .font(.system(size: isLandscape ? 24 : 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color.white)
                }

                Button {
                    triggerGachaRoll()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "die.face.5.fill")
                            .font(.subheadline.weight(.bold))
                            .rotationEffect(.degrees(isRollingGacha ? 360 : 0))
                            .animation(
                                isRollingGacha
                                    ? .linear(duration: 0.35).repeatForever(autoreverses: false)
                                    : .default,
                                value: isRollingGacha
                            )
                        Text(isRollingGacha ? "rolling!!" : "Roll a track")
                            .font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.86), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isRollingGacha || gachaPool.isEmpty)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 22)
        }
        .frame(width: width, height: height)
        .clipped()
    }

    private func speedDialHeroPage(width: CGFloat, height: CGFloat, safeTop: CGFloat, isLandscape: Bool) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: isLandscape ? 5 : 3)
        let tileSize: CGFloat = isLandscape ? 72 : 82

        return VStack(alignment: .leading, spacing: 12) {
            Spacer(minLength: max(safeTop, 36) + 38)
            Text("Speed Dial")
                .font(.title2.weight(.heavy))
                .foregroundStyle(Color.white)

            LazyVGrid(columns: cols, spacing: 10) {
                ForEach(Array(theme.speedDialTracks.prefix(isLandscape ? 5 : 6))) { item in
                    Button {
                        Haptics.light()
                        let tr = Track(
                            id: item.id,
                            title: item.title,
                            artist: item.artist,
                            album: nil,
                            durationSeconds: nil,
                            thumbnailURL: item.artworkURL,
                            albumId: nil,
                            artistId: nil,
                            rank: nil
                        )
                        player.play(track: tr, inQueue: [tr])
                    } label: {
                        ArtworkImageView(
                            candidates: item.artworkURL.flatMap { URL(string: $0) }.map { [$0] } ?? [],
                            size: tileSize,
                            cornerRadius: 16
                        )
                        .overlay(
                            VStack {
                                Spacer()
                                Text(item.title)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Color.white)
                                    .lineLimit(1)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 4)
                                    .frame(maxWidth: .infinity)
                                    .background(Color.black.opacity(0.55))
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 16)
        }
        .padding(.horizontal, 22)
        .frame(width: width, height: height)
        .background(
            LinearGradient(
                colors: [Color(white: 0.12), Color.black],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func triggerGachaRoll() {
        let pool = gachaPool
        guard !pool.isEmpty, !isRollingGacha else { return }
        Haptics.medium()
        isRollingGacha = true

        Task {
            for _ in 0..<6 {
                gachaPreviewTrack = pool.randomElement()
                Haptics.selection()
                try? await Task.sleep(nanoseconds: 95_000_000)
            }
            let winner = pool.randomElement() ?? pool[0]
            gachaPreviewTrack = winner
            isRollingGacha = false
            Haptics.medium()
            player.play(track: winner, inQueue: pool)
        }
    }

    // MARK: - Mood Chips (Monochrome Mochy Pills)

    private var moodChipRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(moodChips) { chip in
                    let isSelected = selectedMood?.id == chip.id
                    Button {
                        Haptics.selection()
                        Task { await toggleMood(chip) }
                    } label: {
                        Text(chip.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isSelected ? Color.black : Color.white.opacity(0.88))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(
                                isSelected ? Color.white : NviryaPalette.surface,
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: - Recently Played Shelf (1:1 Mochy Rounded-20 Cards + Waveform Badge)

    private var recentlyPlayedShelf: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text("Recently Played")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.white)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NviryaPalette.inkMuted)
            }
            .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(Array(library.recentlyPlayed.prefix(14))) { track in
                        let isCurrent = player.currentTrack?.id == track.id
                        Button {
                            Haptics.light()
                            player.play(track: track, inQueue: library.recentlyPlayed)
                        } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                ZStack(alignment: .bottomTrailing) {
                                    ArtworkImageView(
                                        candidates: track.highResArtworkCandidates,
                                        size: 152,
                                        cornerRadius: 22
                                    )

                                    if isCurrent {
                                        Image(systemName: "waveform")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(Color.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 5)
                                            .background(Color.black.opacity(0.68), in: Capsule())
                                            .padding(10)
                                    }
                                }

                                Text(track.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.white)
                                    .lineLimit(1)

                                Text(track.artist)
                                    .font(.caption)
                                    .foregroundStyle(NviryaPalette.inkSecondary)
                                    .lineLimit(1)
                            }
                            .frame(width: 152, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                player.playNext(track)
                            } label: {
                                Label("Play Next", systemImage: "text.insert")
                            }
                            Button {
                                library.toggleFavorite(track)
                            } label: {
                                Label(library.isFavorite(track) ? "Remove Favorite" : "Favorite", systemImage: library.isFavorite(track) ? "heart.slash" : "heart")
                            }
                            Button {
                                theme.toggleSpeedDial(track)
                            } label: {
                                Label(theme.isPinnedToSpeedDial(track) ? "Unpin Speed Dial" : "Pin to Speed Dial", systemImage: theme.isPinnedToSpeedDial(track) ? "pin.slash" : "pin")
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    // MARK: - Dynamic Home Sections

    @ViewBuilder
    private func homeSectionView(_ section: BrowseSection) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(section.title)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.white)
                .padding(.horizontal, 20)

            if section.layout == .fourRowSongs || section.layout == .rankedSongs {
                trackColumnShelf(section)
            } else {
                cardShelf(section)
            }
        }
    }

    private func trackColumnShelf(_ section: BrowseSection) -> some View {
        let tracks: [Track] = section.items.compactMap { $0.track }
        let columns = stride(from: 0, to: tracks.count, by: 4).map { idx in
            Array(tracks[idx..<min(idx + 4, tracks.count)])
        }

        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 16) {
                ForEach(Array(columns.enumerated()), id: \.offset) { _, group in
                    VStack(spacing: 4) {
                        ForEach(group) { track in
                            TrackRowView(track: track) {
                                player.play(track: track, inQueue: tracks)
                            }
                        }
                    }
                    .frame(width: 312)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private func cardShelf(_ section: BrowseSection) -> some View {
        let shelfTracks: [Track] = section.items.compactMap { $0.track }

        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(section.items) { item in
                    let isArtist = item.isArtist

                    Button {
                        Haptics.light()
                        handleItemTap(item, shelfTracks: shelfTracks)
                    } label: {
                        VStack(alignment: isArtist ? .center : .leading, spacing: 7) {
                            ArtworkImageView(
                                candidates: item.artworkCandidates,
                                size: 152,
                                cornerRadius: isArtist ? 76 : 20
                            )

                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.white)
                                .lineLimit(2)
                                .multilineTextAlignment(isArtist ? .center : .leading)

                            if !item.subtitle.isEmpty {
                                Text(item.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(NviryaPalette.inkSecondary)
                                    .lineLimit(1)
                            }
                        }
                        .frame(width: 152, alignment: isArtist ? .center : .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private func handleItemTap(_ item: BrowseItem, shelfTracks: [Track]) {
        switch item.kind {
        case .song(let track), .video(let track):
            player.play(track: track, inQueue: shelfTracks.isEmpty ? [track] : shelfTracks)
        case .album(let browseId), .playlist(let browseId):
            navigationPath.append(BrowseDestination.album(browseId: browseId, title: item.title, thumbnailURL: item.thumbnailURL))
        case .artist(let browseId):
            navigationPath.append(BrowseDestination.artist(browseId: browseId, name: item.title, thumbnailURL: item.thumbnailURL))
        }
    }

    // MARK: - Feed Loading

    private func loadFeed(force: Bool) async {
        isLoading = true
        errorMessage = nil
        do {
            let feed = try await InnerTubeService.shared.fetchHomeFeed(params: selectedMood?.params)
            sections = feed.sections
            if !feed.chips.isEmpty && selectedMood == nil {
                moodChips = feed.chips
            }
        } catch {
            errorMessage = "Could not load home feed. Pull down to retry."
        }
        isLoading = false
    }

    private func toggleMood(_ chip: MoodChip) async {
        if selectedMood?.id == chip.id {
            selectedMood = nil
        } else {
            selectedMood = chip
        }
        await loadFeed(force: true)
    }
}
