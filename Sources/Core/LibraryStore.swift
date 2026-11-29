import Foundation
import UIKit

@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var favorites: [Track] = []
    @Published private(set) var playlists: [Playlist] = []
    @Published private(set) var savedAlbums: [SavedAlbum] = []
    @Published private(set) var recentlyPlayed: [Track] = []
    @Published private(set) var recentSearches: [String] = []

    private static let maxRecentTracks = 100
    private static let maxRecentSearches = 30

    private struct Snapshot: Codable {
        var favorites: [Track]
        var playlists: [Playlist]?
        var savedAlbums: [SavedAlbum]?
        var recentlyPlayed: [Track]
        var recentSearches: [String]
    }

    private let fileURL: URL
    private var saveTask: Task<Void, Never>?
    var onMutation: (() -> Void)?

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

    // MARK: - Saved Albums & Playlists

    func isAlbumSaved(_ browseId: String) -> Bool {
        savedAlbums.contains { $0.id == browseId }
    }

    func toggleSavedAlbum(_ album: SavedAlbum) {
        if let idx = savedAlbums.firstIndex(where: { $0.id == album.id }) {
            savedAlbums.remove(at: idx)
        } else {
            savedAlbums.insert(album, at: 0)
        }
        scheduleSave()
    }

    func removeSavedAlbums(at offsets: IndexSet) {
        savedAlbums.remove(atOffsets: offsets)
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
        if let pl = playlists.first(where: { $0.id == id }), let fname = pl.customCoverFilename {
            try? FileManager.default.removeItem(at: coversDirectoryURL.appendingPathComponent(fname))
        }
        playlists.removeAll { $0.id == id }
        scheduleSave()
    }

    private var coversDirectoryURL: URL {
        let dir = fileURL.deletingLastPathComponent().appendingPathComponent("playlist_covers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func playlistCoverImage(for playlist: Playlist) -> UIImage? {
        guard let fname = playlist.customCoverFilename else { return nil }
        let url = coversDirectoryURL.appendingPathComponent(fname)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    func setPlaylistCover(id: UUID, imageData: Data) {
        guard let idx = playlists.firstIndex(where: { $0.id == id }),
              let rawImage = UIImage(data: imageData) else { return }

        let maxDim: CGFloat = 800
        let size = rawImage.size
        let scale = min(1.0, maxDim / max(size.width, size.height, 1))
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            rawImage.draw(in: CGRect(origin: .zero, size: targetSize))
        }

        guard let jpeg = resized.jpegData(compressionQuality: 0.85) else { return }
        let fname = "\(id.uuidString).jpg"
        let dest = coversDirectoryURL.appendingPathComponent(fname)
        try? jpeg.write(to: dest, options: [.atomic])
        playlists[idx].customCoverFilename = fname
        scheduleSave()
    }

    func removePlaylistCover(id: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == id }) else { return }
        if let fname = playlists[idx].customCoverFilename {
            try? FileManager.default.removeItem(at: coversDirectoryURL.appendingPathComponent(fname))
        }
        playlists[idx].customCoverFilename = nil
        scheduleSave()
    }

    func removeTrack(trackId: String, fromPlaylist playlistId: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        playlists[idx].tracks.removeAll { $0.id == trackId }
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

    // MARK: - History & Local Library Search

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

    /// Searches across Favorites, Playlists, and Recently Played without duplicates.
    func searchLocalTracks(query: String) -> [Track] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        var seen = Set<String>()
        var results: [Track] = []
        let pool = favorites + recentlyPlayed + playlists.flatMap(\.tracks)
        for track in pool where !seen.contains(track.id) {
            if track.title.lowercased().contains(q)
                || track.artist.lowercased().contains(q)
                || (track.album?.lowercased().contains(q) ?? false) {
                seen.insert(track.id)
                results.append(track)
            }
        }
        return results
    }

    /// Unique artists from the user's library (favorites + recently played).
    var uniqueArtists: [(name: String, artistId: String?, tracks: [Track])] {
        var map: [String: (name: String, artistId: String?, tracks: [Track])] = [:]
        var seenTrack = Set<String>()
        for track in (favorites + recentlyPlayed) where !seenTrack.contains(track.id) {
            seenTrack.insert(track.id)
            let key = track.artist.lowercased()
            if var entry = map[key] {
                entry.tracks.append(track)
                if entry.artistId == nil, let aid = track.artistId {
                    entry.artistId = aid
                }
                map[key] = entry
            } else {
                map[key] = (name: track.artist, artistId: track.artistId, tracks: [track])
            }
        }
        return map.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    // MARK: - Per-Track Lyrics Sync Offset

    private static let lyricsOffsetPrefix = "nvirya_lyrics_offset_"

    func lyricsOffset(for trackId: String) -> TimeInterval {
        guard !trackId.isEmpty else { return 0 }
        return UserDefaults.standard.double(forKey: Self.lyricsOffsetPrefix + trackId)
    }

    func setLyricsOffset(_ offset: TimeInterval, for trackId: String) {
        guard !trackId.isEmpty else { return }
        let clamped = min(max((offset * 4.0).rounded() / 4.0, -15.0), 15.0)
        let key = Self.lyricsOffsetPrefix + trackId
        if abs(clamped) < 0.001 {
            UserDefaults.standard.removeObject(forKey: key)
        } else {
            UserDefaults.standard.set(clamped, forKey: key)
        }
        onMutation?()
    }

    func allLyricsOffsets() -> [String: TimeInterval] {
        var result: [String: TimeInterval] = [:]
        for (key, value) in UserDefaults.standard.dictionaryRepresentation() where key.hasPrefix(Self.lyricsOffsetPrefix) {
            let trackId = String(key.dropFirst(Self.lyricsOffsetPrefix.count))
            if let num = value as? Double, abs(num) >= 0.01, !trackId.isEmpty {
                result[trackId] = num
            }
        }
        return result
    }

    // MARK: - Cloud Sync Export & Smart Merge

    func exportSyncPayload() -> SyncPayload {
        SyncPayload(
            favorites: favorites,
            playlists: playlists,
            savedAlbums: savedAlbums,
            history: Array(recentlyPlayed.prefix(Self.maxRecentTracks)),
            lyricsOffsets: allLyricsOffsets(),
            updatedAt: Int64(Date().timeIntervalSince1970 * 1000)
        )
    }

    func mergeRemotePayload(_ remote: SyncPayload) {
        // 1. Union of favorites (preserve local order, append missing remote items)
        var favIds = Set(favorites.map(\.id))
        for track in remote.favorites where favIds.insert(track.id).inserted {
            favorites.append(track)
        }

        // 2. Smart merge playlists by UUID (or case-insensitive name), deduplicating tracks
        for remotePl in remote.playlists {
            if let idx = playlists.firstIndex(where: { $0.id == remotePl.id })
                ?? playlists.firstIndex(where: { $0.name.caseInsensitiveCompare(remotePl.name) == .orderedSame }) {
                var existingIds = Set(playlists[idx].tracks.map(\.id))
                for track in remotePl.tracks where existingIds.insert(track.id).inserted {
                    playlists[idx].tracks.append(track)
                }
            } else {
                playlists.append(remotePl)
            }
        }

        // 3. Union of saved albums
        if let remoteAlbums = remote.savedAlbums {
            var albumIds = Set(savedAlbums.map(\.id))
            for album in remoteAlbums where albumIds.insert(album.id).inserted {
                savedAlbums.append(album)
            }
        }

        // 4. Union of history (keep local recency first, cap at maxRecentTracks)
        var histIds = Set(recentlyPlayed.map(\.id))
        for track in remote.history where histIds.insert(track.id).inserted {
            recentlyPlayed.append(track)
        }
        if recentlyPlayed.count > Self.maxRecentTracks {
            recentlyPlayed.removeLast(recentlyPlayed.count - Self.maxRecentTracks)
        }

        // 5. Merge lyrics offsets (only populate missing local offsets so user's local fine-tuning wins)
        for (trackId, offset) in remote.lyricsOffsets where abs(offset) >= 0.01 {
            let key = Self.lyricsOffsetPrefix + trackId
            if UserDefaults.standard.object(forKey: key) == nil {
                UserDefaults.standard.set(offset, forKey: key)
            }
        }

        scheduleSave(notifySync: false)
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return
        }
        self.favorites = snapshot.favorites
        self.playlists = snapshot.playlists ?? []
        self.savedAlbums = snapshot.savedAlbums ?? []
        self.recentlyPlayed = snapshot.recentlyPlayed
        self.recentSearches = snapshot.recentSearches
    }

    private func scheduleSave(notifySync: Bool = true) {
        if notifySync {
            onMutation?()
        }
        let snapshot = Snapshot(
            favorites: favorites,
            playlists: playlists,
            savedAlbums: savedAlbums,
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
