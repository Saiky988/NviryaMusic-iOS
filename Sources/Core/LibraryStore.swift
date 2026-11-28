import Foundation

@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var favorites: [Track] = []
    @Published private(set) var recentlyPlayed: [Track] = []
    @Published private(set) var recentSearches: [String] = []

    private static let maxRecentTracks = 100
    private static let maxRecentSearches = 30

    private struct Snapshot: Codable {
        var favorites: [Track]
        var recentlyPlayed: [Track]
        var recentSearches: [String]
    }

    private let fileURL: URL
    private var saveTask: Task<Void, Never>?

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = appSupport.appendingPathComponent("MochyMusic", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("library.json")
        load()
    }

    func isFavorite(_ track: Track) -> Bool {
        favorites.contains { $0.id == track.id }
    }

    func toggleFavorite(_ track: Track) {
        if let idx = favorites.firstIndex(where: { $0.id == track.id }) {
            favorites.remove(at: idx)
        } else {
            favorites.insert(track, at: 0)
        }
        scheduleSave()
    }

    func recordPlay(_ track: Track) {
        recentlyPlayed.removeAll { $0.id == track.id }
        recentlyPlayed.insert(track, at: 0)
        if recentlyPlayed.count > Self.maxRecentTracks {
            recentlyPlayed.removeLast(recentlyPlayed.count - Self.maxRecentTracks)
        }
        scheduleSave()
    }

    func recordSearch(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        recentSearches.removeAll { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
        recentSearches.insert(trimmed, at: 0)
        if recentSearches.count > Self.maxRecentSearches {
            recentSearches.removeLast(recentSearches.count - Self.maxRecentSearches)
        }
        scheduleSave()
    }

    func removeRecentSearch(_ query: String) {
        recentSearches.removeAll { $0 == query }
        scheduleSave()
    }

    func clearHistory() {
        recentlyPlayed.removeAll()
        recentSearches.removeAll()
        scheduleSave()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return
        }
        self.favorites = snapshot.favorites
        self.recentlyPlayed = snapshot.recentlyPlayed
        self.recentSearches = snapshot.recentSearches
    }

    private func scheduleSave() {
        let snapshot = Snapshot(
            favorites: favorites,
            recentlyPlayed: recentlyPlayed,
            recentSearches: recentSearches
        )
        let targetURL = fileURL
        saveTask?.cancel()
        saveTask = Task.detached(priority: .utility) {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: targetURL, options: [.atomic])
            }
        }
    }
}
