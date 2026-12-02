import Foundation
import UIKit

@MainActor
final class DownloadManager: ObservableObject {
    @Published private(set) var downloadedTracks: [DownloadedTrack] = []
    @Published private(set) var states: [String: DownloadState] = [:]

    private let baseDirectory: URL
    private let audioDirectory: URL
    private let artworkDirectory: URL
    private let indexURL: URL

    private var activeTasks: [String: Task<Void, Never>] = [:]
    private var queuedTracks: [Track] = []
    private var saveTask: Task<Void, Never>?

    private static let maxConcurrentDownloads = 2

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let root = appSupport
            .appendingPathComponent("NviryaMusic", isDirectory: true)
            .appendingPathComponent("downloads", isDirectory: true)
        self.baseDirectory = root
        self.audioDirectory = root.appendingPathComponent("audio", isDirectory: true)
        self.artworkDirectory = root.appendingPathComponent("artwork", isDirectory: true)
        self.indexURL = root.appendingPathComponent("downloads.json")

        let fm = FileManager.default
        try? fm.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
        try? fm.createDirectory(at: artworkDirectory, withIntermediateDirectories: true)
        Self.excludeFromBackup(root)

        loadIndex()
    }

    // MARK: - Queries

    func isDownloaded(_ trackId: String) -> Bool {
        localAudioURL(for: trackId) != nil
    }

    func state(for trackId: String) -> DownloadState {
        states[trackId] ?? .idle
    }

    func downloadedEntry(for trackId: String) -> DownloadedTrack? {
        downloadedTracks.first { $0.id == trackId }
    }

    func localAudioURL(for trackId: String) -> URL? {
        guard let entry = downloadedEntry(for: trackId) else { return nil }
        let url = audioDirectory.appendingPathComponent(entry.audioFileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func localArtworkURL(for trackId: String) -> URL? {
        guard let entry = downloadedEntry(for: trackId),
              let artName = entry.artworkFileName else { return nil }
        let url = artworkDirectory.appendingPathComponent(artName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    var totalStorageBytes: Int64 {
        downloadedTracks.reduce(0) { $0 + $1.fileSizeBytes }
    }

    var formattedTotalStorage: String {
        ByteCountFormatter.string(fromByteCount: totalStorageBytes, countStyle: .file)
    }

    // MARK: - Actions

    func download(track: Track) {
        if isDownloaded(track.id) || (states[track.id]?.isActive == true) {
            return
        }

        Haptics.light()
        enqueueTracks([track])
    }

    func downloadAll(tracks: [Track]) {
        let pending = tracks.filter { !isDownloaded($0.id) && !(states[$0.id]?.isActive ?? false) }
        guard !pending.isEmpty else { return }

        Haptics.medium()
        enqueueTracks(pending)
    }

    private func enqueueTracks(_ tracks: [Track]) {
        for track in tracks where !queuedTracks.contains(where: { $0.id == track.id }) && activeTasks[track.id] == nil {
            states[track.id] = .queued
            queuedTracks.append(track)
        }
        drainQueue()
    }

    private func drainQueue() {
        while activeTasks.count < Self.maxConcurrentDownloads, !queuedTracks.isEmpty {
            let next = queuedTracks.removeFirst()
            states[next.id] = .resolving
            let task = Task { [weak self] in
                guard let self else { return }
                await self.performDownload(track: next)
            }
            activeTasks[next.id] = task
        }
    }

    func cancelDownload(trackId: String) {
        Haptics.light()
        queuedTracks.removeAll { $0.id == trackId }
        activeTasks[trackId]?.cancel()
        activeTasks[trackId] = nil
        states[trackId] = nil
        drainQueue()
    }

    func removeDownload(trackId: String) {
        cancelDownload(trackId: trackId)
        guard let idx = downloadedTracks.firstIndex(where: { $0.id == trackId }) else { return }
        let entry = downloadedTracks.remove(at: idx)

        let audioURL = audioDirectory.appendingPathComponent(entry.audioFileName)
        try? FileManager.default.removeItem(at: audioURL)
        if let artName = entry.artworkFileName {
            let artURL = artworkDirectory.appendingPathComponent(artName)
            try? FileManager.default.removeItem(at: artURL)
        }
        states[trackId] = nil
        scheduleSave()
    }

    func removeAllDownloads() {
        queuedTracks.removeAll()
        for trackId in Array(activeTasks.keys) {
            activeTasks[trackId]?.cancel()
        }
        activeTasks.removeAll()
        states.removeAll()

        for entry in downloadedTracks {
            let audioURL = audioDirectory.appendingPathComponent(entry.audioFileName)
            try? FileManager.default.removeItem(at: audioURL)
            if let artName = entry.artworkFileName {
                let artURL = artworkDirectory.appendingPathComponent(artName)
                try? FileManager.default.removeItem(at: artURL)
            }
        }
        downloadedTracks.removeAll()
        scheduleSave()
    }

    /// Creates a cleanly named temporary copy (`Title - Artist.ext`) suitable for iOS Share Sheet / Save to Files.
    func prepareExportURL(for trackId: String) -> URL? {
        guard let entry = downloadedEntry(for: trackId),
              let sourceURL = localAudioURL(for: trackId) else { return nil }

        let baseTitle = entry.track.artist.isEmpty
            ? entry.track.title
            : "\(entry.track.title) - \(entry.track.artist)"
        let cleanName = DownloadAPIService.sanitizeFilename(baseTitle, ext: entry.fileExtension)
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(cleanName)

        let fm = FileManager.default
        if fm.fileExists(atPath: tempURL.path) {
            try? fm.removeItem(at: tempURL)
        }
        do {
            try fm.copyItem(at: sourceURL, to: tempURL)
            return tempURL
        } catch {
            return sourceURL
        }
    }

    // MARK: - Internal Pipeline

    private func performDownload(track: Track) async {
        defer {
            activeTasks[track.id] = nil
            drainQueue()
        }

        do {
            let resolved = try await DownloadAPIService.shared.resolveDownloadStream(for: track)
            try Task.checkCancellation()

            let safeId = Self.safeStorageId(track.id)
            let audioFileName = "\(safeId).\(resolved.fileExtension)"
            let destinationURL = audioDirectory.appendingPathComponent(audioFileName)

            states[track.id] = .downloading(
                progress: 0,
                receivedBytes: 0,
                totalBytes: resolved.expectedSizeBytes > 0 ? resolved.expectedSizeBytes : nil
            )

            let trackId = track.id
            let downloadedSize = try await DownloadAPIService.shared.downloadFile(
                from: resolved.url,
                to: destinationURL,
                expectedSize: resolved.expectedSizeBytes,
                customHeaders: resolved.customHeaders
            ) { [weak self] received, total in
                Task { @MainActor [weak self] in
                    guard let self, self.activeTasks[trackId] != nil else { return }
                    let pct: Double
                    if let total, total > 0 {
                        pct = min(1.0, max(0.0, Double(received) / Double(total)))
                    } else {
                        pct = 0
                    }
                    self.states[trackId] = .downloading(
                        progress: pct,
                        receivedBytes: received,
                        totalBytes: total
                    )
                }
            }

            try Task.checkCancellation()

            // Persist offline artwork if available
            let artworkFileName = await cacheOfflineArtwork(
                for: track,
                extraCandidate: resolved.thumbnailURL,
                safeId: safeId
            )

            let finalTrack = Track(
                id: track.id,
                title: track.title.isEmpty ? (resolved.title ?? "Unknown Title") : track.title,
                artist: track.artist.isEmpty ? (resolved.author ?? "Unknown Artist") : track.artist,
                album: track.album,
                durationSeconds: track.durationSeconds ?? resolved.durationSeconds,
                thumbnailURL: track.thumbnailURL ?? resolved.thumbnailURL,
                albumId: track.albumId,
                artistId: track.artistId,
                rank: track.rank
            )

            let entry = DownloadedTrack(
                id: track.id,
                track: finalTrack,
                audioFileName: audioFileName,
                artworkFileName: artworkFileName,
                fileExtension: resolved.fileExtension,
                fileSizeBytes: downloadedSize,
                sourceKind: resolved.sourceKind,
                downloadedAt: Date()
            )

            downloadedTracks.removeAll { $0.id == track.id }
            downloadedTracks.insert(entry, at: 0)
            states[track.id] = nil
            scheduleSave()
            Haptics.light()
        } catch is CancellationError {
            states[track.id] = nil
        } catch {
            states[track.id] = .failed(error.localizedDescription)
        }
    }

    private func cacheOfflineArtwork(for track: Track, extraCandidate: String?, safeId: String) async -> String? {
        var candidates = track.highResArtworkCandidates
        if let extraCandidate, let extraURL = URL(string: extraCandidate), !candidates.contains(extraURL) {
            candidates.insert(extraURL, at: 0)
        }
        guard let image = await ImageCache.shared.loadImage(from: candidates),
              let jpeg = image.jpegData(compressionQuality: 0.90) else {
            return nil
        }
        let fileName = "\(safeId).jpg"
        let dest = artworkDirectory.appendingPathComponent(fileName)
        do {
            try jpeg.write(to: dest, options: [.atomic])
            Self.excludeFromBackup(dest)
            return fileName
        } catch {
            return nil
        }
    }

    // MARK: - Persistence

    private func loadIndex() {
        guard let data = try? Data(contentsOf: indexURL),
              let items = try? JSONDecoder().decode([DownloadedTrack].self, from: data) else {
            return
        }
        // Only keep entries whose audio file still exists on disk
        self.downloadedTracks = items.filter { entry in
            FileManager.default.fileExists(atPath: audioDirectory.appendingPathComponent(entry.audioFileName).path)
        }
    }

    private func scheduleSave() {
        let snapshot = downloadedTracks
        let targetURL = indexURL
        saveTask?.cancel()
        saveTask = Task.detached(priority: .utility) {
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard !Task.isCancelled else { return }
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: targetURL, options: [.atomic])
            }
        }
    }

    private static func safeStorageId(_ id: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = id.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let result = String(cleaned)
        return result.isEmpty ? UUID().uuidString : result
    }

    private static func excludeFromBackup(_ url: URL) {
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutable = url
        try? mutable.setResourceValues(values)
    }
}
