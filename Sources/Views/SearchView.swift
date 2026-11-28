import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore

    @State private var query: String = ""
    @State private var suggestions: [String] = []
    @State private var results: [Track] = []
    @State private var isSearching: Bool = false
    @State private var errorMessage: String?
    @State private var suggestionTask: Task<Void, Never>?
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            Group {
                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    emptySearchContent
                } else if isSearching {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if !results.isEmpty {
                    List {
                        ForEach(results) { track in
                            TrackRowView(track: track) {
                                player.play(track: track, inQueue: results)
                            }
                            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 16))
                        }

                        if player.currentTrack != nil {
                            Color.clear
                                .frame(height: 98)
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                        }
                    }
                    .listStyle(.plain)
                } else if !suggestions.isEmpty {
                    List {
                        ForEach(suggestions, id: \.self) { item in
                            Button {
                                Haptics.light()
                                query = item
                                performSearch(item)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "magnifyingglass")
                                        .foregroundStyle(.secondary)
                                    Text(item)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Spacer()
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .listStyle(.plain)
                } else if let errorMessage {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Retry") {
                            performSearch(query)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "music.note")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("No Results")
                            .font(.headline)
                        Text("Try a different song or artist.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("Search")
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Artists, Songs, Lyrics and More")
            .onSubmit(of: .search) {
                performSearch(query)
            }
            .onChange(of: query) { newValue in
                handleQueryChange(newValue)
            }
        }
    }

    @ViewBuilder
    private var emptySearchContent: some View {
        if library.recentSearches.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 38, weight: .light))
                    .foregroundStyle(.secondary)
                Text("Find Your Music")
                    .font(.headline)
                Text("Search songs, artists, and synced lyrics.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                Section {
                    ForEach(library.recentSearches, id: \.self) { recent in
                        Button {
                            Haptics.light()
                            query = recent
                            performSearch(recent)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "clock")
                                    .foregroundStyle(.secondary)
                                Text(recent)
                                    .foregroundStyle(.primary)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                library.removeRecentSearch(recent)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("Recent Searches")
                        Spacer()
                        Button("Clear") {
                            Haptics.light()
                            library.clearRecentSearches()
                        }
                        .font(.subheadline)
                        .foregroundStyle(Brand.accent)
                        .textCase(nil)
                    }
                }

                if player.currentTrack != nil {
                    Color.clear
                        .frame(height: 98)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain)
        }
    }

    private func handleQueryChange(_ newValue: String) {
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        errorMessage = nil
        if trimmed.isEmpty {
            suggestionTask?.cancel()
            searchTask?.cancel()
            suggestions = []
            results = []
            isSearching = false
            return
        }

        results = []
        suggestionTask?.cancel()
        suggestionTask = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            let fetched = await InnerTubeService.shared.searchSuggestions(input: trimmed)
            guard !Task.isCancelled else { return }
            suggestions = fetched
        }
    }

    private func performSearch(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        suggestionTask?.cancel()
        searchTask?.cancel()
        library.recordSearch(trimmed)
        isSearching = true
        errorMessage = nil

        searchTask = Task {
            do {
                let tracks = try await InnerTubeService.shared.searchSongs(query: trimmed)
                guard !Task.isCancelled else { return }
                results = tracks
            } catch {
                guard !Task.isCancelled else { return }
                errorMessage = error.localizedDescription
            }
            isSearching = false
        }
    }
}
