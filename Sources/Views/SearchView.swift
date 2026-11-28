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
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Searching YouTube Music...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if !results.isEmpty {
                    List {
                        Section("\(results.count) Songs") {
                            ForEach(results) { track in
                                TrackRowView(track: track) {
                                    player.play(track: track, inQueue: results)
                                }
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                            }
                        }

                        if player.currentTrack != nil {
                            Color.clear
                                .frame(height: 92)
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                        }
                    }
                    .listStyle(.plain)
                } else if !suggestions.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Suggestions")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                                .padding(.horizontal, 16)

                            VStack(spacing: 8) {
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
                                            Image(systemName: "arrow.up.left")
                                                .font(.caption)
                                                .foregroundStyle(.tertiary)
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 12)
                                        .liquidGlassCard(cornerRadius: 14, ultraThin: true)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                        .padding(.top, 10)
                        .padding(.bottom, player.currentTrack != nil ? 104 : 24)
                    }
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
                        Text("No songs found")
                            .font(.headline)
                        Text("Try another song title or artist name.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("Search")
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Songs, artists, lyrics...")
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
            VStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)
                Text("Search YouTube Music")
                    .font(.headline)
                Text("Find songs, stream native AAC audio, and follow synced lyrics.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                Section("Recent Searches") {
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
                }

                if player.currentTrack != nil {
                    Section {
                        Color.clear
                            .frame(height: 84)
                            .listRowBackground(Color.clear)
                    }
                }
            }
            .listStyle(.insetGrouped)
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
