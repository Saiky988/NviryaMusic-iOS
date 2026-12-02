import Foundation

enum DownloadAPIError: LocalizedError {
    case invalidTargetURL
    case apiError(String)
    case noCompatibleStream
    case httpError(Int)
    case invalidStreamData
    case exceededMaxChunks

    var errorDescription: String? {
        switch self {
        case .invalidTargetURL:
            return "Invalid media URL."
        case .apiError(let message):
            return message
        case .noCompatibleStream:
            return "No iOS-compatible downloadable audio stream found."
        case .httpError(let code):
            return "Download failed with HTTP \(code)."
        case .invalidStreamData:
            return "Downloaded audio stream was empty or invalid."
        case .exceededMaxChunks:
            return "File exceeded maximum download size limit."
        }
    }
}

actor DownloadAPIService {
    static let shared = DownloadAPIService()

    private static let chunkSize: Int64 = 1536 * 1024 // 1.5 MB per Range request (mirrors v4.0.0.js)
    private static let maxChunks = 512                // ~768 MB safety ceiling
    private static let timeoutSeconds: TimeInterval = 30
    private static let grabShortsBase = "https://www.grabshorts.com"
    private static let browserUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Mobile/15E148 Safari/604.1"

    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = Self.timeoutSeconds
        config.timeoutIntervalForResource = 120
        self.session = URLSession(configuration: config)
    }

    // MARK: - Hybrid Stream Resolution (GrabShorts Primary -> InnerTube Fallback)

    func resolveDownloadStream(for track: Track) async throws -> ResolvedDownloadStream {
        let watchURL = "https://music.youtube.com/watch?v=\(track.id)"
        do {
            return try await resolveViaGrabShorts(targetURL: watchURL)
        } catch {
            // Fallback to InnerTube direct audio/mp4 stream for YouTube Music tracks
            return try await resolveViaInnerTube(videoId: track.id, primaryError: error)
        }
    }

    func resolveViaGrabShorts(targetURL: String) async throws -> ResolvedDownloadStream {
        let apiLang = Self.currentApiLang()
        guard let endpoint = URL(string: "\(Self.grabShortsBase)/\(apiLang)/download/all/request") else {
            throw DownloadAPIError.invalidTargetURL
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = Self.timeoutSeconds
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(Self.browserUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(Self.grabShortsBase, forHTTPHeaderField: "Origin")
        request.setValue("\(Self.grabShortsBase)/\(apiLang)", forHTTPHeaderField: "Referer")
        request.httpBody = try JSONEncoder().encode(
            GrabShortsRequest(url: targetURL, platform: "", dt: "")
        )

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw DownloadAPIError.apiError("Invalid server response.")
        }
        guard (200...299).contains(http.statusCode) else {
            throw DownloadAPIError.httpError(http.statusCode)
        }

        let decoded = try JSONDecoder().decode(GrabShortsResponse.self, from: data)
        guard decoded.code == "success", let payload = decoded.data else {
            throw DownloadAPIError.apiError(decoded.codeMsg ?? "Resolver returned an invalid response.")
        }

        guard let selected = Self.selectBestAudioItem(from: payload) else {
            throw DownloadAPIError.noCompatibleStream
        }

        return ResolvedDownloadStream(
            url: selected.url,
            fileExtension: selected.ext,
            expectedSizeBytes: selected.contentLength,
            sourceKind: "grabshorts",
            customHeaders: decoded.downloadHeaders ?? [:],
            title: payload.title,
            author: payload.author,
            thumbnailURL: payload.thumbnail,
            durationSeconds: payload.duration.map { Int($0.rounded()) }
        )
    }

    private func resolveViaInnerTube(videoId: String, primaryError: Error) async throws -> ResolvedDownloadStream {
        let info = try await InnerTubeService.shared.resolveStream(videoId: videoId, forceRefresh: true)
        let lowerMime = info.mimeType.lowercased()
        let isHLS = lowerMime.contains("mpegurl") || info.url.pathExtension.lowercased() == "m3u8"
        guard !isHLS else {
            throw primaryError
        }

        let ext = lowerMime.contains("mp4") ? (lowerMime.contains("audio") ? "m4a" : "mp4") : "m4a"
        return ResolvedDownloadStream(
            url: info.url,
            fileExtension: ext,
            expectedSizeBytes: 0,
            sourceKind: "innertube",
            customHeaders: [:],
            title: nil,
            author: nil,
            thumbnailURL: info.artworkURL,
            durationSeconds: info.durationSeconds
        )
    }

    // MARK: - Chunked Range Downloader (Streaming Directly to Disk)

    func downloadFile(
        from url: URL,
        to destinationURL: URL,
        expectedSize: Int64,
        customHeaders: [String: String] = [:],
        onProgress: @escaping @Sendable (Int64, Int64?) -> Void
    ) async throws -> Int64 {
        let fm = FileManager.default
        let partURL = destinationURL.appendingPathExtension("part")
        if fm.fileExists(atPath: partURL.path) {
            try? fm.removeItem(at: partURL)
        }
        fm.createFile(atPath: partURL.path, contents: nil)

        defer {
            if fm.fileExists(atPath: partURL.path) {
                try? fm.removeItem(at: partURL)
            }
        }

        let handle = try FileHandle(forWritingTo: partURL)
        var handleClosed = false
        defer {
            if !handleClosed {
                try? handle.close()
            }
        }

        var totalBytes: Int64 = max(0, expectedSize)
        var loadedBytes: Int64 = 0
        var chunkIndex = 0
        var useRange = true

        while chunkIndex < Self.maxChunks {
            try Task.checkCancellation()

            let startByte = loadedBytes
            let endByte: Int64 = totalBytes > 0
                ? min(totalBytes - 1, startByte + Self.chunkSize - 1)
                : startByte + Self.chunkSize - 1

            chunkIndex += 1

            let chunkResult: (data: Data, statusCode: Int, contentRangeHeader: String?)
            do {
                chunkResult = try await fetchChunk(
                    url: url,
                    startByte: startByte,
                    endByte: endByte,
                    useRange: useRange,
                    customHeaders: customHeaders
                )
            } catch DownloadAPIError.httpError(let code) where chunkIndex == 1 && useRange && (code == 400 || code == 403 || code == 416) {
                // Mirror v4.0.0.js fallback: if CDN rejects Range on chunk 1, retry once with full GET
                useRange = false
                chunkResult = try await fetchChunk(url: url, startByte: 0, endByte: 0, useRange: false, customHeaders: customHeaders)
            }

            try Task.checkCancellation()

            let receivedSize = Int64(chunkResult.data.count)
            if totalBytes == 0, let header = chunkResult.contentRangeHeader,
               let parsedTotal = Self.parseContentRangeTotal(header) {
                totalBytes = parsedTotal
            }

            if receivedSize > 0 {
                try handle.seekToEnd()
                try handle.write(contentsOf: chunkResult.data)
                loadedBytes += receivedSize
            }

            onProgress(loadedBytes, totalBytes > 0 ? totalBytes : nil)

            if chunkResult.statusCode == 200 || !useRange {
                break
            }
            if totalBytes > 0 && loadedBytes >= totalBytes {
                break
            }
            let requestedLen = endByte - startByte + 1
            if receivedSize < requestedLen || receivedSize == 0 {
                break
            }
        }

        if chunkIndex >= Self.maxChunks && totalBytes > 0 && loadedBytes < totalBytes {
            throw DownloadAPIError.exceededMaxChunks
        }

        guard loadedBytes > 0 else {
            throw DownloadAPIError.invalidStreamData
        }

        try handle.close()
        handleClosed = true

        if fm.fileExists(atPath: destinationURL.path) {
            try fm.removeItem(at: destinationURL)
        }
        try fm.moveItem(at: partURL, to: destinationURL)

        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        var mutableDest = destinationURL
        try? mutableDest.setResourceValues(resourceValues)

        return loadedBytes
    }

    private func fetchChunk(
        url: URL,
        startByte: Int64,
        endByte: Int64,
        useRange: Bool,
        customHeaders: [String: String]
    ) async throws -> (data: Data, statusCode: Int, contentRangeHeader: String?) {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = Self.timeoutSeconds
        request.setValue(Self.browserUserAgent, forHTTPHeaderField: "User-Agent")
        for (key, value) in customHeaders where !key.isEmpty && !value.isEmpty {
            request.setValue(value, forHTTPHeaderField: key)
        }
        if useRange && endByte >= startByte {
            request.setValue("bytes=\(startByte)-\(endByte)", forHTTPHeaderField: "Range")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw DownloadAPIError.invalidStreamData
        }
        guard (200...299).contains(http.statusCode) else {
            throw DownloadAPIError.httpError(http.statusCode)
        }

        let contentRange = http.value(forHTTPHeaderField: "Content-Range")
        return (data, http.statusCode, contentRange)
    }

    // MARK: - Helpers (Ported from v4.0.0.js)

    static func decodeStreamURL(_ rawURL: String?) -> URL? {
        guard let rawURL else { return nil }
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let lower = trimmed.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            return URL(string: trimmed)
        }

        // GrabShorts obfuscates stream URLs as Base64(url).reversed()
        var reversed = String(trimmed.reversed())
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = reversed.count % 4
        if remainder > 0 {
            reversed.append(String(repeating: "=", count: 4 - remainder))
        }

        guard let data = Data(base64Encoded: reversed),
              let decoded = String(data: data, encoding: .utf8) else {
            return nil
        }

        let decodedTrimmed = decoded.trimmingCharacters(in: .whitespacesAndNewlines)
        let decodedLower = decodedTrimmed.lowercased()
        guard decodedLower.hasPrefix("http://") || decodedLower.hasPrefix("https://") else {
            return nil
        }
        return URL(string: decodedTrimmed)
    }

    static func sanitizeFilename(_ raw: String, ext: String = "m4a") -> String {
        let disallowed = CharacterSet(charactersIn: "\\/:*?\"<>|#\u{007F}").union(.controlCharacters)
        let stripped = raw.components(separatedBy: disallowed).joined()
        let collapsed = stripped
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: ". ").union(.whitespacesAndNewlines))

        let truncated = String(collapsed.prefix(64)).trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanExt = ext.lowercased().filter { $0.isLetter || $0.isNumber }
        let finalExt = cleanExt.isEmpty ? "m4a" : cleanExt
        let baseName = truncated.isEmpty ? "\(Int(Date().timeIntervalSince1970))" : truncated
        return "\(baseName).\(finalExt)"
    }

    private static func selectBestAudioItem(from data: GrabShortsData) -> (url: URL, ext: String, contentLength: Int64)? {
        let priorityOrder = ["m4a", "mp3", "aac", "mp4", "mov"]

        func pick(from items: [GrabShortsMediaItem]?) -> (url: URL, ext: String, contentLength: Int64)? {
            guard let items, !items.isEmpty else { return nil }
            let candidates: [(url: URL, ext: String, rank: Int, size: Int64)] = items.compactMap { item in
                guard let url = decodeStreamURL(item.url) else { return nil }
                let ext = (item.extension ?? "mp4").lowercased()
                guard let rank = priorityOrder.firstIndex(of: ext) else { return nil }
                return (url, ext, rank, item.contentLength ?? 0)
            }
            guard let best = candidates.min(by: { lhs, rhs in
                if lhs.rank != rhs.rank { return lhs.rank < rhs.rank }
                return lhs.size > rhs.size
            }) else {
                return nil
            }
            return (best.url, best.ext, best.size)
        }

        if let audioMatch = pick(from: data.audios) {
            return audioMatch
        }
        return pick(from: data.normals)
    }

    private static func parseContentRangeTotal(_ header: String) -> Int64? {
        guard let slashIdx = header.lastIndex(of: "/") else { return nil }
        let suffix = header[header.index(after: slashIdx)...].trimmingCharacters(in: .whitespacesAndNewlines)
        return Int64(suffix)
    }

    private static func currentApiLang() -> String {
        let code = Locale.current.language.languageCode?.identifier.lowercased() ?? "en"
        if code.hasPrefix("vi") { return "vi" }
        if code.hasPrefix("zh") { return "zh" }
        return "en"
    }
}
