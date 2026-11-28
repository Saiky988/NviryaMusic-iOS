import SwiftUI

// MARK: - Apple Music Editorial Category Card

struct AppleMusicCategoryCard: View {
    let category: MoodCategory

    var body: some View {
        ZStack {
            LinearGradient(
                colors: category.richGradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Subtle ambient top-left glow
            RadialGradient(
                colors: [Color.white.opacity(0.16), Color.clear],
                center: .topLeading,
                startRadius: 4,
                endRadius: 110
            )

            // Clipped monochrome SF Symbol watermark at top-right / bottom-right
            GeometryReader { geo in
                Image(systemName: category.watermarkSymbol)
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.22))
                    .rotationEffect(.degrees(-12))
                    .position(x: geo.size.width - 26, y: geo.size.height - 28)
            }
            .allowsHitTesting(false)

            // Bottom-left bold white editorial title
            VStack {
                Spacer()
                HStack {
                    Text(category.title)
                        .font(.headline.bold())
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .shadow(color: Color.black.opacity(0.18), radius: 2, y: 1)
                    Spacer(minLength: 28)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .frame(height: 88)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.36), Color.white.opacity(0.06)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
        )
        .shadow(color: Color.black.opacity(0.10), radius: 6, y: 3)
    }
}


// MARK: - Shared Apple Music Browse Section Renderer

struct BrowseSectionView: View {
    let section: BrowseSection
    let onNavigate: (BrowseDestination) -> Void

    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader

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
            }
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
                        onNavigate(.category(browseId: moreId, params: section.moreParams, title: section.title))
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
        let isRanked = section.layout == .rankedSongs
        let columns = stride(from: 0, to: section.items.count, by: 4).map { start in
            Array(section.items[start..<min(start + 4, section.items.count)])
        }

        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 14) {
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
                                .padding(.vertical, 7)

                                if rowIdx < colItems.count - 1 {
                                    Divider()
                                        .padding(.leading, (item.rank != nil ? 84 : 60))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, isRanked ? 14 : 0)
                    .padding(.vertical, isRanked ? 6 : 0)
                    .frame(width: isRanked ? 324 : 312)
                    .background {
                        if isRanked {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(.regularMaterial)
                        }
                    }
                    .overlay {
                        if isRanked {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                        }
                    }
                    .shadow(color: isRanked ? Color.black.opacity(0.07) : Color.clear, radius: 10, y: 4)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, isRanked ? 4 : 0)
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
                    AppleMusicCategoryCard(category: cat)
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
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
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
            .padding(.bottom, 24)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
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

// MARK: - Artist Detail View

struct ArtistDetailView: View {
    let browseId: String
    let initialName: String
    let initialThumbnailURL: String?

    @EnvironmentObject private var player: AudioPlayerManager
    @State private var detail: ArtistDetail?
    @State private var isLoading: Bool = true
    @State private var showAllTopSongs: Bool = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                heroBanner

                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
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
                    .padding(.top, 32)
                } else if let detail {
                    if !detail.topSongs.isEmpty {
                        topSongsSection(detail.topSongs)
                    }

                    ForEach(detail.sections) { section in
                        NavigationLinkSectionWrapper(section: section)
                    }

                    if let desc = detail.description, !desc.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("About")
                                .font(.title2.bold())
                            Text(desc)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(6)
                        }
                        .padding(.horizontal, 20)
                    }
                }
            }
            .padding(.bottom, 24)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .task {
            await loadArtist()
        }
    }

    private var heroBanner: some View {
        let candidates = detail?.artworkCandidates
            ?? ArtworkURLHelper.highResCandidates(from: initialThumbnailURL)
        let displayName = detail?.name ?? initialName

        return ZStack(alignment: .bottomLeading) {
            GeometryReader { geo in
                ArtworkImageView(candidates: candidates, size: max(geo.size.width, 320), cornerRadius: 0)
                    .frame(width: geo.size.width, height: 270)
                    .clipped()
            }
            .frame(height: 270)

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.35), Color.black.opacity(0.82)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 270)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(displayName)
                        .font(.largeTitle.bold())
                        .foregroundStyle(Color.white)
                        .lineLimit(2)

                    if let subs = detail?.subscribers, !subs.isEmpty {
                        Text(subs)
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.78))
                    }
                }

                Spacer()

                if let first = detail?.topSongs.first, let songs = detail?.topSongs {
                    Button {
                        player.play(track: first, inQueue: songs)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 48, height: 48)
                            .background(Brand.accent, in: Circle())
                            .shadow(color: Brand.accent.opacity(0.4), radius: 8, y: 4)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .frame(height: 270)
    }

    private func topSongsSection(_ songs: [Track]) -> some View {
        let visible = showAllTopSongs ? songs : Array(songs.prefix(5))
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Top Songs")
                    .font(.title2.bold())
                Spacer()
                if songs.count > 5 {
                    Button(showAllTopSongs ? "Show Less" : "See All") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showAllTopSongs.toggle()
                        }
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Brand.accent)
                }
            }
            .padding(.horizontal, 20)

            LazyVStack(spacing: 0) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { idx, track in
                    TrackRowView(track: track) {
                        player.play(track: track, inQueue: songs)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 7)

                    if idx < visible.count - 1 {
                        Divider().padding(.leading, 80)
                    }
                }
            }
        }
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
            .padding(.bottom, 24)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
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
