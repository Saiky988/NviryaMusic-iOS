import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct LibraryBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var favorites: [Track] = []
    @Published private(set) var playlists: [Playlist] = []
    @Published private(set) var recentlyPlayed: [Track] = []
    @Published private(set) var recentSearches: [String] = []

    private static let maxRecentTracks = 100
    private static let maxRecentSearches = 30

    private struct Snapshot: Codable {
        var favorites: [Track]
        var playlists: [Playlist]?
        var recentlyPlayed: [Track]
        var recentSearches: [String]
    }

    private let fileURL: URL
    private var saveTask: Task<Void, Never>?

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = appSupport.appendingPathComponent("NviryaMusic", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("library.json")
        load()
    }

    // MARK: - Favorites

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

    // MARK: - Playlists

    func createPlaylist(name: String, initialTrack: Track? = nil) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let tracks = initialTrack.map { [$0] } ?? []
        let playlist = Playlist(name: trimmed, tracks: tracks)
        playlists.insert(playlist, at: 0)
        scheduleSave()
    }

    func renamePlaylist(id: UUID, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[idx].name = trimmed
        scheduleSave()
    }

    func deletePlaylists(at offsets: IndexSet) {
        playlists.remove(atOffsets: offsets)
        scheduleSave()
    }

    func deletePlaylist(id: UUID) {
        playlists.removeAll { $0.id == id }
        scheduleSave()
    }

    func addTrack(_ track: Track, toPlaylist playlistId: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        if !playlists[idx].tracks.contains(where: { $0.id == track.id }) {
            playlists[idx].tracks.append(track)
            scheduleSave()
        }
    }

    func removeTracks(at offsets: IndexSet, fromPlaylist playlistId: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        playlists[idx].tracks.remove(atOffsets: offsets)
        scheduleSave()
    }

    func moveTracks(from source: IndexSet, to destination: Int, inPlaylist playlistId: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        playlists[idx].tracks.move(fromOffsets: source, toOffset: destination)
        scheduleSave()
    }

    // MARK: - History

    func recordPlay(_ track: Track) {
        recentlyPlayed.removeAll { $0.id == track.id }
        recentlyPlayed.insert(track, at: 0)
        if recentlyPlayed.count > Self.maxRecentTracks {
            recentlyPlayed.removeLast(recentlyPlayed.count - Self.maxRecentTracks)
        }
        scheduleSave()
    }

    func removeFromRecentlyPlayed(_ track: Track) {
        recentlyPlayed.removeAll { $0.id == track.id }
        scheduleSave()
    }

    func clearRecentlyPlayed() {
        recentlyPlayed.removeAll()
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

    func clearRecentSearches() {
        recentSearches.removeAll()
        scheduleSave()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return
        }
        self.favorites = snapshot.favorites
        self.playlists = snapshot.playlists ?? []
        self.recentlyPlayed = snapshot.recentlyPlayed
        self.recentSearches = snapshot.recentSearches
    }

    private func scheduleSave() {
        let snapshot = Snapshot(
            favorites: favorites,
            playlists: playlists,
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
