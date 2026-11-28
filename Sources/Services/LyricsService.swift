import Foundation

private final class CachedLyricsBox: NSObject {
    let result: LyricsResult
    init(_ result: LyricsResult) { self.result = result }
}

actor LyricsService {
    static let shared = LyricsService()

    private let session: URLSession
    private let cache = NSCache<NSString, CachedLyricsBox>()
    private var musixmatchToken: String?

    private static let musixmatchTokenKey = "nvirya_musixmatch_user_token"
    private static let musixmatchBase = "https://apic.musixmatch.com/ws/1.1/"
    private static let musixmatchAppId = "android-player-v1.0"

    private static let titleCleanupPatterns: [NSRegularExpression] = [
        #"\s*\(.*?(official|video|audio|lyrics|lyric|visualizer|hd|hq|4k|remaster|remix|live|acoustic|version|edit|extended|radio|clean|explicit).*?\)"#,
        #"\s*\[.*?(official|video|audio|lyrics|lyric|visualizer|hd|hq|4k|remaster|remix|live|acoustic|version|edit|extended|radio|clean|explicit).*?\]"#,
        #"\s*【.*?】"#,
        #"\s*\|.*$"#,
        #"\s*-\s*(official|video|audio|lyrics|lyric|visualizer).*$"#,
        #"\s*\(feat\..*?\)"#,
        #"\s*\(ft\..*?\)"#,
        #"\s*feat\..*$"#,
        #"\s*ft\..*$"#
    ].compactMap { try? NSRegularExpression(pattern: $0, options: [.caseInsensitive]) }

    private static let artistSeparators = [
        " & ", " and ", ", ", " x ", " X ", " feat. ", " feat ", " ft. ", " ft ", " featuring ", " with "
    ]

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 20
        self.session = URLSession(configuration: config)
        self.cache.countLimit = 80
        self.musixmatchToken = UserDefaults.standard.string(forKey: Self.musixmatchTokenKey)
    }

    func clearCache() {
        cache.removeAllObjects()
    }

    func fetchLyrics(
        for track: Track,
        providers: [LyricsProvider] = LyricsProvider.allCases
    ) async -> LyricsResult? {
        let providerKey = providers.map(\.rawValue).joined(separator: ",")
        let cacheKey = "\(track.id)_\(providerKey)" as NSString
        if let cached = cache.object(forKey: cacheKey) {
            return cached.result
        }

        let cleanedTitle = Self.cleanTitle(track.title)
        let cleanedArtist = Self.cleanArtist(track.artist)
        let duration = track.durationSeconds ?? -1

        for provider in providers {
            let result: LyricsResult?
            switch provider {
            case .lrcLib:
                result = await fetchFromLrcLib(
                    title: cleanedTitle,
                    rawTitle: track.title,
                    artist: cleanedArtist,
                    album: track.album,
                    duration: duration
                )
            case .simpMusic:
                result = await fetchFromSimpMusic(videoId: track.id, duration: duration)
            case .musixmatch:
                result = await fetchFromMusixmatch(title: cleanedTitle, artist: cleanedArtist, duration: duration)
            }

            if let result {
                cache.setObject(CachedLyricsBox(result), forKey: cacheKey)
                return result
            }
        }

        return nil
    }

    // MARK: - 1. LrcLib

    private struct LrcLibTrack: Decodable {
        let id: Int
        let trackName: String
        let artistName: String
        let duration: Double
        let plainLyrics: String?
        let syncedLyrics: String?
    }

    private func fetchFromLrcLib(
        title: String,
        rawTitle: String,
        artist: String,
        album: String?,
        duration: Int
    ) async -> LyricsResult? {
        var candidates = await queryLrcLib(trackName: title, artistName: artist, albumName: album, query: nil)
        if candidates.isEmpty {
            candidates = await queryLrcLib(trackName: title, artistName: nil, albumName: nil, query: nil)
        }
        if candidates.isEmpty {
            candidates = await queryLrcLib(trackName: nil, artistName: nil, albumName: nil, query: "\(artist) \(title)")
        }
        if candidates.isEmpty && title != rawTitle.trimmingCharacters(in: .whitespaces) {
            candidates = await queryLrcLib(trackName: rawTitle, artistName: artist, albumName: nil, query: nil)
        }
        guard !candidates.isEmpty else { return nil }

        let best: LrcLibTrack?
        if duration > 0 {
            let syncedMatch = candidates
                .filter { $0.syncedLyrics != nil && abs(Int($0.duration) - duration) <= 5 }
                .min { abs(Int($0.duration) - duration) < abs(Int($1.duration) - duration) }
            best = syncedMatch ?? candidates
                .filter { abs(Int($0.duration) - duration) <= 5 }
                .min { abs(Int($0.duration) - duration) < abs(Int($1.duration) - duration) }
        } else {
            best = candidates.max { lhs, rhs in
                score(lhs, title: title, artist: artist) < score(rhs, title: title, artist: artist)
            }
        }

        guard let match = best else { return nil }
        if let synced = match.syncedLyrics, !synced.isEmpty {
            let parsed = Self.parseLRC(synced)
            if !parsed.isEmpty {
                return LyricsResult(lines: parsed, isSynced: true, provider: "LRCLIB")
            }
        }
        if let plain = match.plainLyrics, !plain.isEmpty {
            return LyricsResult(lines: Self.parsePlain(plain), isSynced: false, provider: "LRCLIB")
        }
        return nil
    }

    private func queryLrcLib(
        trackName: String?,
        artistName: String?,
        albumName: String?,
        query: String?
    ) async -> [LrcLibTrack] {
        var components = URLComponents(string: "https://lrclib.net/api/search")
        var items: [URLQueryItem] = []
        if let query { items.append(URLQueryItem(name: "q", value: query)) }
        if let trackName { items.append(URLQueryItem(name: "track_name", value: trackName)) }
        if let artistName { items.append(URLQueryItem(name: "artist_name", value: artistName)) }
        if let albumName { items.append(URLQueryItem(name: "album_name", value: albumName)) }
        components?.queryItems = items

        guard let url = components?.url else { return [] }
        var request = URLRequest(url: url)
        request.setValue("NviryaMusic-iOS/1.0 (+https://github.com/nvirya)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              http.statusCode == 200,
              let decoded = try? JSONDecoder().decode([LrcLibTrack].self, from: data) else {
            return []
        }
        return decoded.filter { $0.syncedLyrics != nil || $0.plainLyrics != nil }
    }

    private func score(_ track: LrcLibTrack, title: String, artist: String) -> Double {
        let titleSim = Self.similarity(title, track.trackName)
        let artistSim = Self.similarity(artist, track.artistName)
        return (titleSim + artistSim) / 2.0 + (track.syncedLyrics != nil ? 0.15 : 0.0)
    }

    // MARK: - 2. SimpMusic

    private struct SimpMusicResponse: Decodable {
        let type: String?
        let data: [SimpMusicTrack]?
    }

    private struct SimpMusicTrack: Decodable {
        let durationSeconds: Int?
        let syncedLyrics: String?
        let plainLyric: String?
        let richSyncLyrics: String?
    }

    private func fetchFromSimpMusic(videoId: String, duration: Int) async -> LyricsResult? {
        let endpoints = [
            "https://api-lyrics.simpmusic.org/v1/\(videoId)",
            "https://musicfy-yt-music-server.onrender.com/v1/\(videoId)"
        ]

        for endpoint in endpoints {
            guard let url = URL(string: endpoint) else { continue }
            var request = URLRequest(url: url)
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.setValue("SimpMusicLyrics/1.0", forHTTPHeaderField: "User-Agent")

            guard let (data, response) = try? await session.data(for: request),
                  let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let decoded = try? JSONDecoder().decode(SimpMusicResponse.self, from: data),
                  decoded.type == "success",
                  let tracks = decoded.data,
                  !tracks.isEmpty else {
                continue
            }

            let filtered: [SimpMusicTrack]
            if duration > 0 {
                let matching = tracks.filter { abs(($0.durationSeconds ?? 0) - duration) <= 10 }
                filtered = matching.isEmpty ? tracks : matching
            } else {
                filtered = tracks
            }

            let best = filtered.min {
                abs(($0.durationSeconds ?? 0) - max(duration, 0)) < abs(($1.durationSeconds ?? 0) - max(duration, 0))
            } ?? filtered.first

            guard let match = best else { continue }
            if let synced = match.syncedLyrics, !synced.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let parsed = Self.parseLRC(synced)
                if !parsed.isEmpty {
                    return LyricsResult(lines: parsed, isSynced: true, provider: "SimpMusic")
                }
            }
            if let plain = match.plainLyric, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return LyricsResult(lines: Self.parsePlain(plain), isSynced: false, provider: "SimpMusic")
            }
        }

        return nil
    }

    // MARK: - 3. Musixmatch

    private func fetchFromMusixmatch(title: String, artist: String, duration: Int) async -> LyricsResult? {
        guard let searchBody = await callMusixmatch(
            method: "track.search",
            params: [
                "q_track": title,
                "q_artist": artist,
                "page_size": "8",
                "s_track_rating": "desc"
            ]
        ),
        let trackList = searchBody["track_list"] as? [[String: Any]] else {
            return nil
        }

        let candidates = trackList.compactMap { $0["track"] as? [String: Any] }
        let matched = candidates.first { item in
            let name = (item["track_name"] as? String) ?? ""
            let art = (item["artist_name"] as? String) ?? ""
            let len = item["track_length"] as? Int
            let lenOK = duration <= 0 || len == nil || abs((len ?? 0) - duration) <= 5
            return lenOK && Self.similarity(title, name) >= 0.55 && Self.similarity(artist, art) >= 0.5
        } ?? candidates.first

        guard let trackObj = matched,
              let trackId = trackObj["track_id"] as? Int else {
            return nil
        }

        if let subBody = await callMusixmatch(
            method: "track.subtitle.get",
            params: [
                "track_id": "\(trackId)",
                "subtitle_format": "lrc"
            ]
        ),
        let subtitle = subBody["subtitle"] as? [String: Any],
        let lrcText = subtitle["subtitle_body"] as? String,
        !lrcText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let parsed = Self.parseLRC(lrcText)
            if !parsed.isEmpty {
                return LyricsResult(lines: parsed, isSynced: true, provider: "Musixmatch")
            }
        }

        if let lyricsBody = await callMusixmatch(
            method: "track.lyrics.get",
            params: ["track_id": "\(trackId)"]
        ),
        let lyricsObj = lyricsBody["lyrics"] as? [String: Any],
        let plainText = lyricsObj["lyrics_body"] as? String,
        !plainText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let cleaned = plainText.components(separatedBy: "*******").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? plainText
            if !cleaned.isEmpty {
                return LyricsResult(lines: Self.parsePlain(cleaned), isSynced: false, provider: "Musixmatch")
            }
        }

        return nil
    }

    private func callMusixmatch(method: String, params: [String: String]) async -> [String: Any]? {
        for attempt in 0..<2 {
            guard let token = await resolveMusixmatchToken(forceFresh: attempt > 0) else { return nil }
            var allParams = params
            allParams["usertoken"] = token

            guard let message = await rawMusixmatchGet(method: method, params: allParams),
                  let header = message["header"] as? [String: Any],
                  let status = header["status_code"] as? Int else {
                return nil
            }
            if status == 200 {
                return message["body"] as? [String: Any]
            }
            if status != 401 {
                return nil
            }
        }
        return nil
    }

    private func resolveMusixmatchToken(forceFresh: Bool) async -> String? {
        if !forceFresh, let token = musixmatchToken, !token.isEmpty {
            return token
        }
        guard let message = await rawMusixmatchGet(method: "token.get", params: [:]),
              let body = message["body"] as? [String: Any],
              let newToken = body["user_token"] as? String,
              newToken.contains(where: { $0 != "0" }) else {
            return musixmatchToken
        }
        musixmatchToken = newToken
        UserDefaults.standard.set(newToken, forKey: Self.musixmatchTokenKey)
        return newToken
    }

    private func rawMusixmatchGet(method: String, params: [String: String]) async -> [String: Any]? {
        var components = URLComponents(string: Self.musixmatchBase + method)
        var queryItems = [
            URLQueryItem(name: "app_id", value: Self.musixmatchAppId),
            URLQueryItem(name: "format", value: "json")
        ]
        for (key, value) in params {
            queryItems.append(URLQueryItem(name: key, value: value))
        }
        components?.queryItems = queryItems
        guard let url = components?.url else { return nil }

        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              http.statusCode == 200,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return root["message"] as? [String: Any]
    }

    // MARK: - LRC & Plain Parser

    static func parseLRC(_ raw: String) -> [LyricLine] {
        let pattern = #"\[(\d{1,2}):(\d{2})(?:[\.:](\d{1,3}))?\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        var parsed: [(TimeInterval, String)] = []
        let lines = raw.components(separatedBy: .newlines)

        for line in lines {
            let nsLine = line as NSString
            let matches = regex.matches(in: line, range: NSRange(location: 0, length: nsLine.length))
            guard !matches.isEmpty else { continue }

            let lastEnd = matches.last.map { $0.range.location + $0.range.length } ?? 0
            let lyricText = nsLine.substring(from: lastEnd).trimmingCharacters(in: .whitespacesAndNewlines)

            for match in matches {
                let minStr = nsLine.substring(with: match.range(at: 1))
                let secStr = nsLine.substring(with: match.range(at: 2))
                let fracRange = match.range(at: 3)
                let fracStr = fracRange.location != NSNotFound ? nsLine.substring(with: fracRange) : "0"

                let minutes = Double(minStr) ?? 0
                let seconds = Double(secStr) ?? 0
                let fraction: Double
                if fracStr.count == 3 {
                    fraction = (Double(fracStr) ?? 0) / 1000.0
                } else if fracStr.count == 2 {
                    fraction = (Double(fracStr) ?? 0) / 100.0
                } else {
                    fraction = (Double(fracStr) ?? 0) / 10.0
                }
                let timestamp = minutes * 60.0 + seconds + fraction
                if !lyricText.isEmpty {
                    parsed.append((timestamp, lyricText))
                }
            }
        }

        parsed.sort { $0.0 < $1.0 }
        return parsed.enumerated().map { idx, item in
            LyricLine(id: idx, time: item.0, text: item.1)
        }
    }

    static func parsePlain(_ raw: String) -> [LyricLine] {
        raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .enumerated()
            .map { idx, text in LyricLine(id: idx, time: 0, text: text) }
    }

    // MARK: - Text Normalization & Similarity

    static func cleanTitle(_ title: String) -> String {
        var cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        for regex in titleCleanupPatterns {
            let range = NSRange(location: 0, length: (cleaned as NSString).length)
            cleaned = regex.stringByReplacingMatches(in: cleaned, range: range, withTemplate: "")
        }
        let result = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? title : result
    }

    static func cleanArtist(_ artist: String) -> String {
        let trimmed = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        for sep in artistSeparators {
            if let range = trimmed.range(of: sep, options: .caseInsensitive) {
                return String(trimmed[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return trimmed
    }

    static func similarity(_ a: String, _ b: String) -> Double {
        let s1 = a.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let s2 = b.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if s1 == s2 { return 1.0 }
        if s1.isEmpty || s2.isEmpty { return 0.0 }
        if s1.contains(s2) || s2.contains(s1) { return 0.8 }

        let aChars = Array(s1)
        let bChars = Array(s2)
        var prev = Array(0...bChars.count)
        var curr = Array(repeating: 0, count: bChars.count + 1)

        for i in 1...aChars.count {
            curr[0] = i
            for j in 1...bChars.count {
                let cost = aChars[i - 1] == bChars[j - 1] ? 0 : 1
                curr[j] = min(prev[j] + 1, curr[j - 1] + 1, prev[j - 1] + cost)
            }
            swap(&prev, &curr)
        }
        let maxLen = max(aChars.count, bChars.count)
        return 1.0 - (Double(prev[bChars.count]) / Double(maxLen))
    }
}
