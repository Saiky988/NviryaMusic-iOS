import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var theme: PlayerThemeStore
    @EnvironmentObject private var audioFX: AudioFXManager

    @State private var chips: [MoodChip] = []
    @State private var selectedChipId: String?
    @State private var sections: [BrowseSection] = []
    @State private var continuationToken: String?
    @State private var isLoading: Bool = false
    @State private var isLoadingMore: Bool = false
    @State private var errorMessage: String?
    @State private var navigationPath = NavigationPath()
    @State private var showAccountSheet: Bool = false
    @State private var showAudioFXSheet: Bool = false
    @State private var showStudioSheet: Bool = false
    @State private var isRollingGacha: Bool = false
    @State private var gachaDiceAngle: Double = 0

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                NviryaPalette.canvas.ignoresSafeArea()

                // Subtle top studio ambient glow
                RadialGradient(
                    colors: [Brand.accent.opacity(0.22), Color.clear],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 340
                )
                .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        studioTopBar

                        if selectedChipId == nil {
                            gachaRandomPlaysCard
                                .padding(.horizontal, 20)
                        }

                        if !chips.isEmpty {
                            moodChipsBar
                        }

                        if !theme.speedDialTracks.isEmpty && selectedChipId == nil {
                            speedDialSection
                        }

                        if !library.recentlyPlayed.isEmpty && selectedChipId == nil {
                            recentlyPlayedSection
                        }

                        if isLoading && sections.isEmpty {
                            loadingSkeleton
                        } else if let errorMessage, sections.isEmpty {
                            errorView(message: errorMessage)
                        } else {
                            ForEach(sections) { section in
                                BrowseSectionView(section: section) { dest in
                                    navigationPath.append(dest)
                                }
                            }

                            if continuationToken != nil {
                                HStack {
                                    Spacer()
                                    if isLoadingMore {
                                        ProgressView()
                                            .tint(Color.white)
                                            .padding(.vertical, 16)
                                    } else {
                                        Color.clear
                                            .frame(height: 1)
                                            .onAppear {
                                                Task { await loadMore() }
                                            }
                                    }
                                    Spacer()
                                }
                            }
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, player.currentTrack != nil ? 156 : 96)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAccountSheet) {
                AccountView()
            }
            .sheet(isPresented: $showAudioFXSheet) {
                AudioFXView()
            }
            .sheet(isPresented: $showStudioSheet) {
                PlayerStudioView()
            }
            .navigationDestination(for: BrowseDestination.self) { dest in
                BrowseDestinationView(destination: dest)
            }
            .refreshable {
                await loadHome(params: activeChipParams, force: true)
            }
            .task {
                if sections.isEmpty {
                    await loadHome(params: nil, force: false)
                }
            }
        }
    }

    // MARK: - Nvirya Studio Top Bar (Zero Apple Music Chrome, Clean in Portrait & Landscape)

    private var studioTopBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Brand.accent)
                        .frame(width: 32, height: 32)
                    Image(systemName: "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.white)
                        .offset(x: 1)
                }

                VStack(alignment: .leading, spacing: 0) {
                    Text("Nvirya")
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color.white)
                    Text("STUDIO")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(2.0)
                        .foregroundStyle(Brand.accent)
                }
            }

            Spacer()

            Button {
                Haptics.light()
                showStudioSheet = true
            } label: {
                Image(systemName: "paintpalette.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .frame(width: 36, height: 36)
                    .background(NviryaPalette.surfaceElevated, in: Circle())
                    .overlay(Circle().strokeBorder(NviryaPalette.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                Haptics.light()
                showAudioFXSheet = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(audioFX.hasActiveEffects ? Brand.accent : Color.white.opacity(0.85))
                    .frame(width: 36, height: 36)
                    .background(NviryaPalette.surfaceElevated, in: Circle())
                    .overlay(Circle().strokeBorder(audioFX.hasActiveEffects ? Brand.accent.opacity(0.6) : NviryaPalette.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)

            AccountAvatarButton {
                showAccountSheet = true
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
    }

    // MARK: - Mochy-Inspired Gacha "Random Plays" Hero Card

    private var gachaPool: [Track] {
        var pool: [Track] = []
        pool.append(contentsOf: library.favorites)
        pool.append(contentsOf: library.recentlyPlayed)
        for sec in sections {
            for item in sec.items {
                if case .song(let track) = item.kind {
                    pool.append(track)
                }
            }
        }
        var seen = Set<String>()
        return pool.filter { seen.insert($0.id).inserted }
    }

    private var gachaRandomPlaysCard: some View {
        let previewTracks = Array(gachaPool.prefix(2))
        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Gacha here!")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.white.opacity(0.68))
                    Text("Random plays")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Button {
                    rollGachaTrack()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "die.face.5.fill")
                            .font(.subheadline.weight(.bold))
                            .rotationEffect(.degrees(gachaDiceAngle))
                        Text(isRollingGacha ? "Rolling..." : "Roll a track")
                            .font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Color.white, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 8)

            ZStack {
                if previewTracks.count >= 2 {
                    ArtworkImageView(candidates: previewTracks[1].highResArtworkCandidates, size: 74, cornerRadius: 14)
                        .rotationEffect(.degrees(10))
                        .offset(x: 14, y: 6)
                        .opacity(0.75)
                }
                if let first = previewTracks.first {
                    ArtworkImageView(candidates: first.highResArtworkCandidates, size: 84, cornerRadius: 16)
                        .rotationEffect(.degrees(-5))
                        .shadow(color: Color.black.opacity(0.45), radius: 12, y: 6)
                } else {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Brand.accent.opacity(0.30))
                        .frame(width: 80, height: 80)
                        .overlay(
                            Image(systemName: "play.fill")
                                .font(.title2)
                                .foregroundStyle(Color.white)
                        )
                }
            }
            .frame(width: 104, height: 92)
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.12, green: 0.15, blue: 0.28),
                    Color(red: 0.08, green: 0.09, blue: 0.14)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private func rollGachaTrack() {
        let pool = gachaPool
        guard !pool.isEmpty else { return }
        Haptics.medium()
        isRollingGacha = true
        withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) {
            gachaDiceAngle += 360
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
            isRollingGacha = false
            if let picked = pool.randomElement() {
                player.play(track: picked, inQueue: pool.shuffled())
            }
        }
    }

    // MARK: - Mood Chips

    private var activeChipParams: String? {
        chips.first(where: { $0.id == selectedChipId })?.params
    }

    private var moodChipsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(chips) { chip in
                    let isSelected = selectedChipId == chip.id
                    Button {
                        Haptics.selection()
                        if isSelected {
                            selectedChipId = nil
                            Task { await loadHome(params: nil, force: true) }
                        } else {
                            selectedChipId = chip.id
                            Task { await loadHome(params: chip.params, force: true) }
                        }
                    } label: {
                        Text(chip.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.82))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? Brand.accent : NviryaPalette.surfaceElevated,
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(isSelected ? Color.clear : NviryaPalette.stroke, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: - Speed Dial Section

    private var speedDialSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Speed Dial", systemImage: "pin.fill")
                    .font(.title3.bold())
                    .foregroundStyle(Color.white)
                Spacer()
                Text("\(theme.speedDialTracks.count)/9")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(NviryaPalette.inkSecondary)
            }
            .padding(.horizontal, 20)

            LazyVGrid(
                columns: [
                    GridItem(.adaptive(minimum: 100, maximum: 140), spacing: 12)
                ],
                spacing: 12
            ) {
                ForEach(theme.speedDialTracks) { track in
                    Button {
                        Haptics.light()
                        player.play(track: track, inQueue: theme.speedDialTracks)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            ArtworkImageView(
                                candidates: track.highResArtworkCandidates,
                                cornerRadius: 12
                            )
                            .aspectRatio(1, contentMode: .fit)
                            Text(track.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.white)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.caption2)
                                .foregroundStyle(NviryaPalette.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            theme.toggleSpeedDial(track)
                        } label: {
                            Label("Unpin from Speed Dial", systemImage: "pin.slash")
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: - Recently Played Shelf

    private var recentlyPlayedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recently Played")
                    .font(.title3.bold())
                    .foregroundStyle(Color.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NviryaPalette.inkMuted)
            }
            .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(library.recentlyPlayed.prefix(14)) { track in
                        let isCurrent = player.currentTrack?.id == track.id
                        Button {
                            Haptics.light()
                            player.play(track: track, inQueue: library.recentlyPlayed)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .bottomTrailing) {
                                    ArtworkImageView(
                                        candidates: track.highResArtworkCandidates,
                                        size: 146,
                                        cornerRadius: 16
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(isCurrent ? Brand.accent : Color.white.opacity(0.08), lineWidth: isCurrent ? 2 : 1)
                                    )

                                    if isCurrent {
                                        Image(systemName: "waveform")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(Color.white)
                                            .padding(6)
                                            .background(Brand.accent, in: Circle())
                                            .padding(8)
                                    }
                                }
                                Text(track.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(isCurrent ? Brand.accent : Color.white)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.caption)
                                    .foregroundStyle(NviryaPalette.inkSecondary)
                                    .lineLimit(1)
                            }
                            .frame(width: 146)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    // MARK: - Loading & Error States

    private func errorView(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(NviryaPalette.inkSecondary)
            Text("Unable to load Home")
                .font(.headline)
                .foregroundStyle(Color.white)
            Text(message)
                .font(.caption)
                .foregroundStyle(NviryaPalette.inkSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button("Try Again") {
                Task { await loadHome(params: activeChipParams, force: true) }
            }
            .buttonStyle(.borderedProminent)
            .tint(Brand.accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
    }

    private var loadingSkeleton: some View {
        VStack(alignment: .leading, spacing: 26) {
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 12) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 150, height: 22)
                        .padding(.horizontal, 20)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(0..<3, id: \.self) { _ in
                                VStack(alignment: .leading, spacing: 8) {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(Color.white.opacity(0.07))
                                        .frame(width: 146, height: 146)
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color.white.opacity(0.06))
                                        .frame(width: 112, height: 13)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
            }
        }
        .redacted(reason: .placeholder)
    }

    private func loadHome(params: String?, force: Bool) async {
        guard !isLoading else { return }
        if !force && !sections.isEmpty { return }
        isLoading = true
        errorMessage = nil
        do {
            let feed = try await InnerTubeService.shared.fetchHomeFeed(params: params)
            if params == nil && !feed.chips.isEmpty {
                chips = feed.chips
            }
            sections = feed.sections
            continuationToken = feed.continuation
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func loadMore() async {
        guard !isLoadingMore, let token = continuationToken else { return }
        isLoadingMore = true
        do {
            let more = try await InnerTubeService.shared.fetchHomeFeed(continuation: token)
            let existingIds = Set(sections.map(\.id))
            let newSections = more.sections.filter { !existingIds.contains($0.id) }
            sections.append(contentsOf: newSections)
            continuationToken = more.continuation
        } catch {
            continuationToken = nil
        }
        isLoadingMore = false
    }
}
