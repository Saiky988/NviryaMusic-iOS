import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var theme: PlayerThemeStore

    @State private var chips: [MoodChip] = []
    @State private var selectedChipId: String?
    @State private var sections: [BrowseSection] = []
    @State private var continuationToken: String?
    @State private var isLoading: Bool = false
    @State private var isLoadingMore: Bool = false
    @State private var errorMessage: String?
    @State private var navigationPath = NavigationPath()
    @State private var showAccountSheet: Bool = false
    @State private var showInlineNavTitle: Bool = false

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    HStack(alignment: .center) {
                        Text("Home")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Color.primary)
                        Spacer()
                        AccountAvatarButton {
                            showAccountSheet = true
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 44)
                    .background(
                        GeometryReader { geo in
                            Color.clear
                                .onChange(of: geo.frame(in: .named("homeScroll")).minY) { y in
                                    let shouldShow = y < -34
                                    if shouldShow != showInlineNavTitle {
                                        showInlineNavTitle = shouldShow
                                    }
                                }
                        }
                    )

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
                        VStack(spacing: 12) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.system(size: 36, weight: .light))
                                .foregroundStyle(.secondary)
                            Text("Unable to load Home")
                                .font(.headline)
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(.secondary)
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
                .padding(.top, 6)
                .padding(.bottom, player.currentTrack != nil ? 86 : 24)
            }
            .coordinateSpace(name: "homeScroll")
            .overlay(alignment: .top) {
                FloatingGlassHeaderBar(title: "Home", isVisible: showInlineNavTitle)
            }
            .background(Color(uiColor: .systemBackground))
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAccountSheet) {
                AccountView()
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
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? Brand.accent : Color(uiColor: .secondarySystemFill),
                                in: Capsule(style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var speedDialSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Speed Dial", systemImage: "pin.fill")
                    .font(.title3.bold())
                    .foregroundStyle(Color.primary)
                Spacer()
                Text("\(theme.speedDialTracks.count)/9")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Color.secondary)
            }
            .padding(.horizontal, 20)

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)
                ],
                spacing: 10
            ) {
                ForEach(theme.speedDialTracks) { track in
                    Button {
                        Haptics.light()
                        player.play(track: track, inQueue: theme.speedDialTracks)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            ArtworkImageView(
                                candidates: track.highResArtworkCandidates,
                                cornerRadius: 10
                            )
                            .aspectRatio(1, contentMode: .fit)
                            Text(track.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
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

    private var recentlyPlayedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recently Played")
                .font(.title2.bold())
                .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(Array(library.recentlyPlayed.prefix(15))) { track in
                        Button {
                            player.play(track: track, inQueue: library.recentlyPlayed)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ArtworkImageView(candidates: track.highResArtworkCandidates, size: 148, cornerRadius: 11)
                                    .shadow(color: Color.black.opacity(0.10), radius: 6, y: 3)

                                Text(track.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(player.currentTrack?.id == track.id ? Brand.accent : Color.primary)
                                    .lineLimit(1)

                                Text(track.artist)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .frame(width: 148, alignment: .leading)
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

                            if let albumId = track.albumId {
                                Button {
                                    navigationPath.append(BrowseDestination.album(
                                        browseId: albumId,
                                        title: track.album ?? track.title,
                                        thumbnailURL: track.thumbnailURL
                                    ))
                                } label: {
                                    Label("Go to Album", systemImage: "square.stack")
                                }
                            }

                            if let artistId = track.artistId {
                                Button {
                                    navigationPath.append(BrowseDestination.artist(
                                        browseId: artistId,
                                        name: track.artist,
                                        thumbnailURL: track.thumbnailURL
                                    ))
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
    }

    private var loadingSkeleton: some View {
        VStack(alignment: .leading, spacing: 26) {
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 12) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: 150, height: 22)
                        .padding(.horizontal, 20)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(0..<3, id: \.self) { _ in
                                VStack(alignment: .leading, spacing: 8) {
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(Color.primary.opacity(0.07))
                                        .frame(width: 154, height: 154)
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color.primary.opacity(0.06))
                                        .frame(width: 116, height: 13)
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
