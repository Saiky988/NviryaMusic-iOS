import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var downloads: DownloadManager

    @State private var query: String = ""
    @State private var scope: SearchScope = .catalog
    @State private var activeFilter: SearchFilter = .all
    @State private var results: [SearchResultItem] = []
    @State private var suggestions: [String] = []
    @State private var browseCategories: [MoodCategory] = []
    @State private var isSearching: Bool = false
    @State private var hasSubmitted: Bool = false
    @State private var errorMessage: String?

    @State private var searchTask: Task<Void, Never>?
    @State private var suggestionTask: Task<Void, Never>?
    @State private var navigationPath = NavigationPath()
    @State private var showAccountSheet: Bool = false
    @FocusState private var isSearchFocused: Bool

    private let categoryColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    /// True while typing or viewing search results — collapses the large "Search" title
    /// exactly like Apple Music so the header never eats vertical space.
    private var isSearchActive: Bool {
        isSearchFocused || !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            VStack(spacing: 0) {
                if !isSearchActive {
                    HStack(alignment: .center) {
                        Text("Search")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Color.primary)
                        Spacer()
                        AccountAvatarButton {
                            showAccountSheet = true
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 44)
                    .padding(.bottom, 6)
                    .transition(.opacity)
                }

                searchHeaderBar

                // Show Nvirya Music / Library scope picker ONLY while actively typing (before submit),
                // matching Apple Music's clean search flow.
                if isSearchActive && !hasSubmitted {
                    Picker("Scope", selection: $scope) {
                        ForEach(SearchScope.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                }

                // Show compact filter pills ONLY on submitted catalog results (with scope hidden).
                if scope == .catalog && hasSubmitted && !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    filterPillsBar
                }

                contentBody
            }
            .background(Color(uiColor: .systemBackground))
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAccountSheet) {
                AccountView()
            }
            .navigationDestination(for: BrowseDestination.self) { dest in
                BrowseDestinationView(destination: dest)
            }
            .task {
                if browseCategories.isEmpty {
                    await loadBrowseCategories()
                }
            }
        }
        .onChange(of: query) { newValue in
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                suggestions = []
                results = []
                hasSubmitted = false
                errorMessage = nil
                searchTask?.cancel()
                suggestionTask?.cancel()
                return
            }
            if scope == .library {
                hasSubmitted = true
                return
            }
            hasSubmitted = false
            fetchSuggestionsDebounced(for: trimmed)
        }
        .onChange(of: scope) { newScope in
            if newScope == .catalog, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, hasSubmitted {
                performSearch(query, filter: activeFilter, recordHistory: false)
            }
        }
    }

    // MARK: - Compact Apple Music Search Bar

    private var searchHeaderBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                TextField("Artists, Songs, Albums, Lyrics...", text: $query)
                    .focused($isSearchFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit {
                        submitQuery(query)
                    }

                if !query.isEmpty {
                    Button {
                        query = ""
                        results = []
                        suggestions = []
                        hasSubmitted = false
                        isSearchFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if isSearchActive {
                Button("Cancel") {
                    withAnimation(.easeOut(duration: 0.2)) {
                        isSearchFocused = false
                        query = ""
                        results = []
                        suggestions = []
                        hasSubmitted = false
                        activeFilter = .all
                    }
                }
                .font(.body)
                .foregroundStyle(Brand.accent)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, isSearchActive ? 8 : 4)
        .padding(.bottom, 10)
        .animation(.easeOut(duration: 0.2), value: isSearchActive)
    }

    // MARK: - Apple Music Minimal Filter Bar (Solid Red Active Pill, Clean Unselected Labels)

    private var filterPillsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(SearchFilter.allCases) { filter in
                    let isSelected = activeFilter == filter
                    Button {
                        Haptics.selection()
                        activeFilter = filter
                        performSearch(query, filter: filter, recordHistory: false)
                    } label: {
                        Text(filter.label)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                isSelected ? Brand.accent : Color.clear,
                                in: Capsule(style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    // MARK: - Main Content Body

    @ViewBuilder
    private var contentBody: some View {
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            emptyBrowseState
        } else if scope == .library {
            librarySearchResults
        } else if !hasSubmitted {
            suggestionsView
        } else if isSearching {
            VStack(spacing: 12) {
                ProgressView()
                Text("Searching...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage {
            VStack(spacing: 12) {
                Text(errorMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                Button("Retry") {
                    performSearch(query, filter: activeFilter, recordHistory: false)
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if results.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 34, weight: .light))
                    .foregroundStyle(.secondary)
                Text("No Results for \"\(query)\"")
                    .font(.headline)
                Text("Try a different spelling or filter.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            catalogResultsList
        }
    }

    // MARK: - Empty State (Recent Searches + Clean Native Categories)

    private var emptyBrowseState: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if !library.recentSearches.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Recently Searched")
                                .font(.title3.bold())
                            Spacer()
                            Button("Clear") {
                                Haptics.light()
                                library.clearRecentSearches()
                            }
                            .font(.subheadline)
                            .foregroundStyle(Brand.accent)
                        }
                        .padding(.horizontal, 20)

                        ForEach(library.recentSearches.prefix(6), id: \.self) { recent in
                            HStack(spacing: 12) {
                                Button {
                                    submitQuery(recent)
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "clock")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                        Text(recent)
                                            .font(.body)
                                            .foregroundStyle(Color.primary)
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    library.removeRecentSearch(recent)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                        .frame(width: 28, height: 28)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 6)

                            Divider().padding(.leading, 50)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 14) {
                    Text("Browse Categories")
                        .font(.title3.bold())
                        .padding(.horizontal, 20)

                    LazyVGrid(columns: categoryColumns, spacing: 12) {
                        ForEach(displayedCategories) { cat in
                            Button {
                                Haptics.light()
                                if cat.browseId.isEmpty {
                                    submitQuery(cat.title)
                                } else {
                                    navigationPath.append(BrowseDestination.category(
                                        browseId: cat.browseId,
                                        params: cat.params,
                                        title: cat.title
                                    ))
                                }
                            } label: {
                                NativeCategoryTile(title: cat.title)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, player.currentTrack != nil ? 86 : 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var displayedCategories: [MoodCategory] {
        if !browseCategories.isEmpty {
            return Array(browseCategories.prefix(14))
        }
        return [
            MoodCategory(id: "fb_vpop", title: "V-Pop", browseId: "", params: nil, accentColorValue: nil),
            MoodCategory(id: "fb_pop", title: "Pop", browseId: "", params: nil, accentColorValue: nil),
            MoodCategory(id: "fb_chill", title: "Chill", browseId: "", params: nil, accentColorValue: nil),
            MoodCategory(id: "fb_hiphop", title: "Hip-Hop", browseId: "", params: nil, accentColorValue: nil),
            MoodCategory(id: "fb_kpop", title: "K-Pop", browseId: "", params: nil, accentColorValue: nil),
            MoodCategory(id: "fb_rnb", title: "R&B", browseId: "", params: nil, accentColorValue: nil),
            MoodCategory(id: "fb_workout", title: "Workout", browseId: "", params: nil, accentColorValue: nil),
            MoodCategory(id: "fb_focus", title: "Focus", browseId: "", params: nil, accentColorValue: nil)
        ]
    }

    // MARK: - Live Suggestions View

    private var suggestionsView: some View {
        List {
            Button {
                submitQuery(query)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Brand.accent)
                    Text("Search for \"\(query)\"")
                        .font(.body.weight(.medium))
                        .foregroundStyle(Brand.accent)
                }
            }

            ForEach(suggestions, id: \.self) { suggestion in
                Button {
                    submitQuery(suggestion)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(suggestion)
                            .font(.body)
                            .foregroundStyle(Color.primary)
                        Spacer()
                        Image(systemName: "arrow.up.left")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - Catalog Results List

    private var catalogResultsList: some View {
        let allSongTracks = results.compactMap(\.track)

        return List {
            ForEach(results) { item in
                switch item.kind {
                case .song(let track), .video(let track):
                    TrackRowView(
                        track: track,
                        onTap: {
                            isSearchFocused = false
                            let q = allSongTracks.isEmpty ? [track] : allSongTracks
                            player.play(track: track, inQueue: q)
                        },
                        onGoToAlbum: { bid, title, thumb in
                            isSearchFocused = false
                            navigationPath.append(BrowseDestination.album(browseId: bid, title: title, thumbnailURL: thumb))
                        },
                        onGoToArtist: { bid, name, thumb in
                            isSearchFocused = false
                            navigationPath.append(BrowseDestination.artist(browseId: bid, name: name, thumbnailURL: thumb))
                        }
                    )
                    .listRowInsets(EdgeInsets(top: 7, leading: 20, bottom: 7, trailing: 16))

                case .artist(let browseId):
                    Button {
                        isSearchFocused = false
                        Haptics.light()
                        navigationPath.append(BrowseDestination.artist(
                            browseId: browseId,
                            name: item.title,
                            thumbnailURL: item.thumbnailURL
                        ))
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkImageView(candidates: item.artworkCandidates, size: 52, cornerRadius: 26)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(Color.primary)
                                    .lineLimit(1)
                                Text(item.subtitle.isEmpty ? "Artist" : item.subtitle)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 7, leading: 20, bottom: 7, trailing: 16))

                case .album(let browseId), .playlist(let browseId):
                    let subtitleText: String = {
                        let sub = item.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
                        if sub.isEmpty { return item.typeLabel }
                        if sub.lowercased().hasPrefix(item.typeLabel.lowercased()) { return sub }
                        return "\(item.typeLabel) · \(sub)"
                    }()

                    Button {
                        isSearchFocused = false
                        Haptics.light()
                        navigationPath.append(BrowseDestination.album(
                            browseId: browseId,
                            title: item.title,
                            thumbnailURL: item.thumbnailURL
                        ))
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkImageView(candidates: item.artworkCandidates, size: 52, cornerRadius: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(Color.primary)
                                    .lineLimit(1)
                                Text(subtitleText)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 7, leading: 20, bottom: 7, trailing: 16))
                }
            }

            if player.currentTrack != nil {
                Color.clear
                    .frame(height: 80)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - Local Library Search Results

    private var librarySearchResults: some View {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let baseLocal = library.searchLocalTracks(query: query)
        let seenIds = Set(baseLocal.map(\.id))
        let downloadedMatches = downloads.downloadedTracks
            .map(\.track)
            .filter { !seenIds.contains($0.id) }
            .filter {
                $0.title.lowercased().contains(q)
                    || $0.artist.lowercased().contains(q)
                    || ($0.album?.lowercased().contains(q) ?? false)
            }
        let localTracks = baseLocal + downloadedMatches
        let matchedAlbums = library.savedAlbums.filter {
            $0.title.lowercased().contains(q) || $0.artist.lowercased().contains(q)
        }

        return Group {
            if localTracks.isEmpty && matchedAlbums.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("No Matches in Your Library")
                        .font(.headline)
                    Button("Search Nvirya Music Instead") {
                        scope = .catalog
                        submitQuery(query)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Brand.accent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    if !matchedAlbums.isEmpty {
                        Section("Saved Albums") {
                            ForEach(matchedAlbums) { album in
                                Button {
                                    navigationPath.append(BrowseDestination.album(
                                        browseId: album.id,
                                        title: album.title,
                                        thumbnailURL: album.thumbnailURL
                                    ))
                                } label: {
                                    HStack(spacing: 12) {
                                        ArtworkImageView(candidates: album.artworkCandidates, size: 48, cornerRadius: 8)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(album.title)
                                                .font(.body.weight(.medium))
                                                .foregroundStyle(Color.primary)
                                                .lineLimit(1)
                                            Text(album.artist)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !localTracks.isEmpty {
                        Section("Songs") {
                            ForEach(localTracks) { track in
                                TrackRowView(track: track) {
                                    isSearchFocused = false
                                    player.play(track: track, inQueue: localTracks)
                                }
                            }
                        }
                    }

                    if player.currentTrack != nil {
                        Color.clear
                            .frame(height: 80)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
                .scrollDismissesKeyboard(.interactively)
            }
        }
    }

    // MARK: - Actions

    private func submitQuery(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        query = trimmed
        isSearchFocused = false
        hasSubmitted = true
        if scope == .catalog {
            performSearch(trimmed, filter: activeFilter, recordHistory: true)
        }
    }

    private func fetchSuggestionsDebounced(for text: String) {
        suggestionTask?.cancel()
        suggestionTask = Task {
            try? await Task.sleep(nanoseconds: 220_000_000)
            guard !Task.isCancelled else { return }
            let fetched = await InnerTubeService.shared.searchSuggestions(input: text)
            guard !Task.isCancelled else { return }
            suggestions = fetched
        }
    }

    private func performSearch(_ text: String, filter: SearchFilter, recordHistory: Bool) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if recordHistory {
            library.recordSearch(trimmed)
        }
        searchTask?.cancel()
        isSearching = true
        errorMessage = nil

        searchTask = Task {
            do {
                let found = try await InnerTubeService.shared.search(query: trimmed, filter: filter)
                guard !Task.isCancelled else { return }
                results = found
            } catch {
                guard !Task.isCancelled else { return }
                errorMessage = error.localizedDescription
            }
            isSearching = false
        }
    }

    private func loadBrowseCategories() async {
        guard let explore = try? await InnerTubeService.shared.fetchExploreFeed() else { return }
        let cats = explore.sections.flatMap(\.moodCategories)
        if !cats.isEmpty {
            browseCategories = cats
        }
    }
}
