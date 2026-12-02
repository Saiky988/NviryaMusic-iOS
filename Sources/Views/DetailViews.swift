import SwiftUI

// MARK: - Native iOS Minimal Category Tile (Zero Gradients / Zero Watermark Clutter)

struct NativeCategoryTile: View {
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .background(
            Color(uiColor: .secondarySystemFill),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }
}

// MARK: - Shared Apple Music Browse Section Renderer

struct BrowseSectionView: View {
    let section: BrowseSection
    let onNavigate: (BrowseDestination) -> Void

    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var downloads: DownloadManager

    @State private var exportItem: ExportItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !section.title.isEmpty {
                sectionHeader
            }

            switch section.layout {
            case .featuredHero:
                featuredHeroCarousel
            case .fourRowSongs, .rankedSongs:
                fourRowSongColumns
            case .wideVideos:
                wideVideoCarousel
            case .moodCategories:
                moodCategoriesGrid
            case .carousel:
                standardCarousel
            case .verticalGrid:
                verticalGridSection
            case .verticalList:
                verticalListSection
            }
        }
        .sheet(item: $exportItem) { item in
            ShareSheet(activityItems: [item.url])
        }
    }

    private var sectionHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                if let strapline = section.strapline, !strapline.isEmpty {
                    Text(strapline.uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                if let moreId = section.moreBrowseId, !moreId.isEmpty {
                    Button {
                        Haptics.light()
                        if moreId.hasPrefix("VL") || moreId.hasPrefix("PL") || moreId.hasPrefix("OLAK") || moreId.hasPrefix("RDCLAK") || moreId.hasPrefix("MPREb") {
                            onNavigate(.album(browseId: moreId, title: section.title, thumbnailURL: section.items.first?.thumbnailURL))
                        } else {
                            onNavigate(.category(browseId: moreId, params: section.moreParams, title: section.title))
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(section.title)
                                .font(.title2.bold())
                                .foregroundStyle(Color.primary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            Image(systemName: "chevron.right")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(section.title)
                        .font(.title2.bold())
                        .foregroundStyle(Color.primary)
                        .lineLimit(2)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
    }

    // MARK: Featured Hero Cards (Apple Music Discover Top Banner)

    private var featuredHeroCarousel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(section.items.prefix(8)) { item in
                    Button {
                        handleItemTap(item, allTracks: section.tracks)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(itemTypeLabel(item).uppercased())
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)

                            Text(item.title)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)

                            Text(item.subtitle.isEmpty ? "Featured" : item.subtitle)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)

                            ZStack(alignment: .bottomLeading) {
                                ArtworkImageView(candidates: item.artworkCandidates, size: 300, cornerRadius: 14)
                                    .frame(width: 300, height: 186)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                LinearGradient(
                                    colors: [Color.clear, Color.black.opacity(0.62)],
                                    startPoint: .center,
                                    endPoint: .bottom
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.white)
                                    .lineLimit(2)
                                    .padding(14)
                            }
                            .frame(width: 300, height: 186)
                            .shadow(color: Color.black.opacity(0.14), radius: 10, y: 4)
                        }
                        .frame(width: 300, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: 4-Row Horizontal Song Columns (Quick Picks & Trending Charts)

    private var fourRowSongColumns: some View {
        let tracks = section.tracks
        let columns = stride(from: 0, to: section.items.count, by: 4).map { start in
            Array(section.items[start..<min(start + 4, section.items.count)])
        }

        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 16) {
                ForEach(Array(columns.enumerated()), id: \.offset) { _, colItems in
                    VStack(spacing: 0) {
                        ForEach(Array(colItems.enumerated()), id: \.element.id) { rowIdx, item in
                            if let track = item.track {
                                TrackRowView(
                                    track: track,
                                    rank: item.rank ?? track.rank,
                                    onTap: {
                                        player.play(track: track, inQueue: tracks)
                                    },
                                    onGoToAlbum: { bid, title, thumb in
                                        onNavigate(.album(browseId: bid, title: title, thumbnailURL: thumb))
                                    },
                                    onGoToArtist: { bid, name, thumb in
                                        onNavigate(.artist(browseId: bid, name: name, thumbnailURL: thumb))
                                    }
                                )
                                .padding(.vertical, 6)

                                if rowIdx < colItems.count - 1 {
                                    Divider()
                                        .padding(.leading, (item.rank != nil ? 86 : 60))
                                }
                            } else {
                                Button {
                                    handleItemTap(item, allTracks: tracks)
                                } label: {
                                    HStack(spacing: 12) {
                                        if let rank = item.rank {
                                            Text("\(rank)")
                                                .font(.subheadline.weight(.bold).monospacedDigit())
                                                .foregroundStyle(Brand.accent)
                                                .frame(width: 24, alignment: .center)
                                        }
                                        ArtworkImageView(
                                            candidates: item.artworkCandidates,
                                            size: 48,
                                            cornerRadius: item.kind == .artist ? 24 : 8
                                        )
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.title)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(Color.primary)
                                                .lineLimit(1)
                                            if !item.subtitle.isEmpty {
                                                Text(item.subtitle)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .padding(.vertical, 6)

                                if rowIdx < colItems.count - 1 {
                                    Divider()
                                        .padding(.leading, (item.rank != nil ? 86 : 60))
                                }
                            }
                        }
                    }
                    .frame(width: 312)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: Wide 16:9 Music Video Carousel

    private var wideVideoCarousel: some View {
        let tracks = section.tracks
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(section.items) { item in
                    Button {
                        handleItemTap(item, allTracks: tracks)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            ZStack(alignment: .bottomTrailing) {
                                ArtworkImageView(candidates: item.artworkCandidates, size: 240, cornerRadius: 12)
                                    .frame(width: 240, height: 135)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .shadow(color: Color.black.opacity(0.12), radius: 6, y: 3)

                                Image(systemName: "play.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color.white)
                                    .padding(7)
                                    .background(.ultraThinMaterial, in: Circle())
                                    .padding(8)
                            }
                            .frame(width: 240, height: 135)

                            Text(item.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)

                            Text(item.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(width: 240, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: Moods & Genres Color-Stripe Cards

    private var moodCategoriesGrid: some View {
        let gridColumns = [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12)
        ]
        // Keep Discover preview concise (6 editorial cards) when a "See All" destination exists;
        // show every category in full 2-column grid on dedicated Moods & Genres pages.
        let visibleCategories: [MoodCategory] = {
            if section.moreBrowseId != nil && section.moodCategories.count > 6 {
                return Array(section.moodCategories.prefix(6))
            }
            return section.moodCategories
        }()

        return LazyVGrid(columns: gridColumns, spacing: 12) {
            ForEach(visibleCategories) { cat in
                Button {
                    Haptics.light()
                    onNavigate(.category(browseId: cat.browseId, params: cat.params, title: cat.title))
                } label: {
                    NativeCategoryTile(title: cat.title)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
    }

    // MARK: Standard Square Album / Playlist / Song & Circular Artist Carousel

    private var standardCarousel: some View {
        let tracks = section.tracks
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(section.items) { item in
                    Button {
                        handleItemTap(item, allTracks: tracks)
                    } label: {
                        if item.isArtist {
                            VStack(spacing: 8) {
                                ArtworkImageView(candidates: item.artworkCandidates, size: 132, cornerRadius: 66)
                                    .shadow(color: Color.black.opacity(0.10), radius: 6, y: 3)

                                Text(item.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.primary)
                                    .lineLimit(1)
                                    .multilineTextAlignment(.center)

                                if !item.subtitle.isEmpty {
                                    Text(item.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .frame(width: 132)
                        } else {
                            let isPlayingItem = item.track.map { $0.id == player.currentTrack?.id } ?? false
                            VStack(alignment: .leading, spacing: 6) {
                                ArtworkImageView(candidates: item.artworkCandidates, size: 154, cornerRadius: 11)
                                    .shadow(color: Color.black.opacity(0.10), radius: 6, y: 3)

                                Text(item.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(isPlayingItem ? Brand.accent : Color.primary)
                                    .lineLimit(1)

                                Text(item.subtitle.isEmpty ? itemTypeLabel(item) : item.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .frame(width: 154, alignment: .leading)
                        }
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        if let track = item.track {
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
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: 2-Column Vertical Grid (Singles & EPs, Artist Albums, Playlists)

    private var verticalGridSection: some View {
        let tracks = section.tracks
        let cols = [
            GridItem(.flexible(), spacing: 14),
            GridItem(.flexible(), spacing: 14)
        ]

        return LazyVGrid(columns: cols, spacing: 20) {
            ForEach(section.items) { item in
                Button {
                    handleItemTap(item, allTracks: tracks)
                } label: {
                    VStack(alignment: item.isArtist ? .center : .leading, spacing: 6) {
                        GeometryReader { geo in
                            ArtworkImageView(
                                candidates: item.artworkCandidates,
                                size: geo.size.width,
                                cornerRadius: item.isArtist ? geo.size.width * 0.5 : 11
                            )
                            .shadow(color: Color.black.opacity(0.10), radius: 6, y: 3)
                        }
                        .aspectRatio(1, contentMode: .fit)

                        Text(item.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)

                        if !item.subtitle.isEmpty {
                            Text(item.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: item.isArtist ? .center : .leading)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
    }

    // MARK: Full Vertical Track List (Live Performances, Charts, Single-Shelf Categories)

    private var verticalListSection: some View {
        let tracks = section.tracks
        return LazyVStack(spacing: 0) {
            ForEach(Array(section.items.enumerated()), id: \.element.id) { idx, item in
                if let track = item.track {
                    TrackRowView(
                        track: track,
                        rank: item.rank ?? track.rank,
                        onTap: {
                            player.play(track: track, inQueue: tracks)
                        },
                        onGoToAlbum: { bid, title, thumb in
                            onNavigate(.album(browseId: bid, title: title, thumbnailURL: thumb))
                        },
                        onGoToArtist: { bid, name, thumb in
                            onNavigate(.artist(browseId: bid, name: name, thumbnailURL: thumb))
                        }
                    )
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)

                    if idx < section.items.count - 1 {
                        Divider().padding(.leading, 80)
                    }
                }
            }
        }
    }

    private func handleItemTap(_ item: BrowseItem, allTracks: [Track]) {
        Haptics.light()
        switch item.kind {
        case .song(let track), .video(let track):
            let q = allTracks.isEmpty ? [track] : allTracks
            player.play(track: track, inQueue: q)
        case .album(let bid), .playlist(let bid):
            onNavigate(.album(browseId: bid, title: item.title, thumbnailURL: item.thumbnailURL))
        case .artist(let bid):
            onNavigate(.artist(browseId: bid, name: item.title, thumbnailURL: item.thumbnailURL))
        }
    }

    private func itemTypeLabel(_ item: BrowseItem) -> String {
        switch item.kind {
        case .song: return "Song"
        case .video: return "Music Video"
        case .album: return "Album"
        case .playlist: return "Playlist"
        case .artist: return "Artist"
        }
    }
}

// MARK: - Album & Playlist Detail View

struct AlbumDetailView: View {
    let browseId: String
    let initialTitle: String
    let initialThumbnailURL: String?

    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var downloads: DownloadManager

    @State private var detail: AlbumDetail?
    @State private var isLoading: Bool = true
    @State private var errorText: String?

    private var isSaved: Bool {
        library.isAlbumSaved(detail?.browseId ?? browseId)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                headerSection
                    .padding(.top, 12)
                    .padding(.bottom, 22)

                if isLoading {
                    ProgressView()
                        .padding(.top, 40)
                } else if let errorText {
                    VStack(spacing: 12) {
                        Text(errorText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("Retry") {
                            Task { await loadDetail() }
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.top, 36)
                } else if let detail {
                    if detail.tracks.isEmpty {
                        Text("No tracks found.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.top, 32)
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(detail.tracks.enumerated()), id: \.element.id) { idx, track in
                                TrackRowView(
                                    track: track,
                                    rank: idx + 1,
                                    onTap: {
                                        player.play(track: track, inQueue: detail.tracks)
                                    }
                                )
                                .padding(.horizontal, 20)
                                .padding(.vertical, 8)

                                if idx < detail.tracks.count - 1 {
                                    Divider().padding(.leading, 86)
                                }
                            }
                        }

                        if let desc = detail.description, !desc.isEmpty {
                            Text(desc)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 20)
                                .padding(.top, 20)
                        }
                    }
                }
            }
            .padding(.bottom, player.currentTrack != nil ? 86 : 24)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if let tracks = detail?.tracks, !tracks.isEmpty {
                    let allDownloaded = tracks.allSatisfy { downloads.isDownloaded($0.id) }
                    Button {
                        downloads.downloadAll(tracks: tracks)
                    } label: {
                        Image(systemName: allDownloaded ? "arrow.down.circle.fill" : "arrow.down.circle")
                            .font(.title3)
                            .foregroundStyle(Brand.accent)
                    }
                    .disabled(allDownloaded)
                }

                Button {
                    Haptics.medium()
                    let saved = SavedAlbum(
                        id: detail?.browseId ?? browseId,
                        title: detail?.title ?? initialTitle,
                        artist: detail?.artistName ?? "",
                        thumbnailURL: detail?.thumbnailURL ?? initialThumbnailURL,
                        year: detail?.year,
                        isPlaylist: detail?.isPlaylist ?? browseId.hasPrefix("VL")
                    )
                    library.toggleSavedAlbum(saved)
                } label: {
                    Image(systemName: isSaved ? "checkmark.circle.fill" : "plus.circle")
                        .font(.title3)
                        .foregroundStyle(Brand.accent)
                }
            }
        }
        .task {
            await loadDetail()
        }
    }

    private var headerSection: some View {
        let candidates = detail?.artworkCandidates
            ?? ArtworkURLHelper.highResCandidates(from: initialThumbnailURL)
        let title = detail?.title ?? initialTitle
        let artistName = detail?.artistName ?? ""
        let metaLine = [detail?.year, detail?.trackCountText]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")

        return VStack(spacing: 14) {
            ArtworkImageView(candidates: candidates, size: 224, cornerRadius: 14)
                .shadow(color: Color.black.opacity(0.22), radius: 18, y: 8)

            VStack(spacing: 4) {
                Text(title)
                    .font(.title2.bold())
                    .foregroundStyle(Color.primary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                if !artistName.isEmpty {
                    if let artistId = detail?.artistId {
                        NavigationLink(value: BrowseDestination.artist(browseId: artistId, name: artistName, thumbnailURL: nil)) {
                            Text(artistName)
                                .font(.title3)
                                .foregroundStyle(Brand.accent)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text(artistName)
                            .font(.title3)
                            .foregroundStyle(Brand.accent)
                    }
                }

                if !metaLine.isEmpty {
                    Text(metaLine)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            if let tracks = detail?.tracks, let first = tracks.first {
                HStack(spacing: 12) {
                    Button {
                        player.play(track: first, inQueue: tracks)
                    } label: {
                        Label("Play", systemImage: "play.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Brand.accent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                            .frame(height: 46)
                            .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
            }
        }
    }

    private func loadDetail() async {
        isLoading = true
        errorText = nil
        do {
            detail = try await InnerTubeService.shared.fetchAlbumOrPlaylist(browseId: browseId)
        } catch {
            errorText = error.localizedDescription
        }
        isLoading = false
    }
}

// MARK: - Artist Detail View (Apple Music Editorial Profile)

struct ArtistDetailView: View {
    let browseId: String
    let initialName: String
    let initialThumbnailURL: String?

    @EnvironmentObject private var player: AudioPlayerManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var detail: ArtistDetail?
    @State private var isLoading: Bool = true
    @State private var showAllTopSongs: Bool = false
    @State private var expandAbout: Bool = false
    @State private var errorText: String?

    private var artworkCandidates: [URL] {
        detail?.artworkCandidates
            ?? ArtworkURLHelper.highResCandidates(from: initialThumbnailURL)
    }

    private var displayName: String {
        detail?.name ?? initialName
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                artistHeader

                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 36)
                } else if let errorText {
                    VStack(spacing: 12) {
                        Text(errorText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("Retry") {
                            Task { await loadArtist() }
                        }
                        .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)
                } else if let detail {
                    if !detail.topSongs.isEmpty {
                        topSongsSection(detail.topSongs)
                    }

                    ForEach(detail.sections) { section in
                        NavigationLinkSectionWrapper(section: section)
                    }

                    if let desc = detail.description, !desc.isEmpty {
                        aboutArtistSection(name: detail.name, description: desc)
                    }
                }
            }
            .padding(.bottom, player.currentTrack != nil ? 96 : 32)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle(displayName)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadArtist()
        }
    }

    // MARK: - Harmonious Native Artist Header (Soft Ambient Aura + Centered Portrait)

    private var artistHeader: some View {
        ZStack(alignment: .top) {
            // Soft blurred ambient artwork wash that dissolves cleanly into systemBackground
            ArtworkImageView(candidates: artworkCandidates, size: 320, cornerRadius: 0)
                .frame(maxWidth: .infinity)
                .frame(height: 240)
                .clipped()
                .blur(radius: 44)
                .scaleEffect(1.18)
                .opacity(colorScheme == .dark ? 0.34 : 0.20)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: Color.black, location: 0.0),
                            .init(color: Color.black.opacity(0.75), location: 0.45),
                            .init(color: Color.clear, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)

            VStack(spacing: 14) {
                // Circular Artist Portrait matching Discover & Search avatars
                ArtworkImageView(candidates: artworkCandidates, size: 164, cornerRadius: 82)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.16),
                        radius: 18,
                        y: 8
                    )
                    .padding(.top, 16)

                VStack(spacing: 5) {
                    Text(displayName)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Color.primary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)

                    if let subs = detail?.subscribers, !subs.isEmpty {
                        Text("Artist · \(subs)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Artist")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 24)

                if let songs = detail?.topSongs, !songs.isEmpty {
                    actionPills(songs: songs)
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func actionPills(songs: [Track]) -> some View {
        HStack(spacing: 12) {
            Button {
                Haptics.light()
                if let first = songs.first {
                    player.play(track: first, inQueue: songs)
                }
            } label: {
                Label("Play", systemImage: "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(Brand.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: Brand.accent.opacity(0.24), radius: 8, y: 4)
            }
            .buttonStyle(.plain)

            Button {
                Haptics.light()
                let shuffled = songs.shuffled()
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
        .padding(.horizontal, 20)
    }

    private func topSongsSection(_ songs: [Track]) -> some View {
        let visible = showAllTopSongs ? songs : Array(songs.prefix(5))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Top Songs")
                    .font(.title2.bold())
                    .foregroundStyle(Color.primary)
                Spacer()
                if songs.count > 5 {
                    Button(showAllTopSongs ? "Show Less" : "See All") {
                        Haptics.light()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showAllTopSongs.toggle()
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Brand.accent)
                }
            }
            .padding(.horizontal, 20)

            LazyVStack(spacing: 0) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { idx, track in
                    TrackRowView(track: track, rank: idx + 1) {
                        player.play(track: track, inQueue: songs)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 7)

                    if idx < visible.count - 1 {
                        Divider().padding(.leading, 86)
                    }
                }
            }
        }
    }

    private func aboutArtistSection(name: String, description: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("About \(name)")
                .font(.title2.bold())
                .foregroundStyle(Color.primary)

            VStack(alignment: .leading, spacing: 8) {
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(expandAbout ? nil : 4)

                Button(expandAbout ? "Show Less" : "Read More") {
                    Haptics.light()
                    withAnimation(.easeInOut(duration: 0.22)) {
                        expandAbout.toggle()
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Brand.accent)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
        }
        .padding(.horizontal, 20)
    }

    private func loadArtist() async {
        isLoading = true
        errorText = nil
        do {
            detail = try await InnerTubeService.shared.fetchArtist(browseId: browseId)
        } catch {
            errorText = error.localizedDescription
        }
        isLoading = false
    }
}

// MARK: - Category / Mood / Charts / New Releases Detail View

struct CategoryDetailView: View {
    let browseId: String
    let params: String?
    let title: String

    @EnvironmentObject private var player: AudioPlayerManager
    @State private var sections: [BrowseSection] = []
    @State private var isLoading: Bool = true
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                } else if let errorText {
                    VStack(spacing: 12) {
                        Text(errorText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("Retry") {
                            Task { await loadCategory() }
                        }
                        .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 60)
                } else if sections.isEmpty {
                    Text("No content available for this category.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                } else {
                    ForEach(sections) { section in
                        NavigationLinkSectionWrapper(section: section)
                    }
                }
            }
            .padding(.top, 12)
            .padding(.bottom, player.currentTrack != nil ? 86 : 24)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .task {
            await loadCategory()
        }
    }

    private func loadCategory() async {
        isLoading = true
        errorText = nil
        do {
            sections = try await InnerTubeService.shared.fetchCategoryFeed(browseId: browseId, params: params)
        } catch {
            errorText = error.localizedDescription
        }
        isLoading = false
    }
}

/// Helper so nested DetailViews can push further BrowseDestinations cleanly inside any NavigationStack.
private struct NavigationLinkSectionWrapper: View {
    let section: BrowseSection
    @State private var activeDestination: BrowseDestination?

    var body: some View {
        BrowseSectionView(section: section) { dest in
            activeDestination = dest
        }
        .background(
            NavigationLink(
                isActive: Binding(
                    get: { activeDestination != nil },
                    set: { if !$0 { activeDestination = nil } }
                ),
                destination: {
                    if let dest = activeDestination {
                        BrowseDestinationView(destination: dest)
                    }
                },
                label: { EmptyView() }
            )
            .hidden()
        )
    }
}

struct BrowseDestinationView: View {
    let destination: BrowseDestination

    var body: some View {
        switch destination {
        case .album(let browseId, let title, let thumb):
            AlbumDetailView(browseId: browseId, initialTitle: title, initialThumbnailURL: thumb)
        case .artist(let browseId, let name, let thumb):
            ArtistDetailView(browseId: browseId, initialName: name, initialThumbnailURL: thumb)
        case .category(let browseId, let params, let title):
            CategoryDetailView(browseId: browseId, params: params, title: title)
        }
    }
}
