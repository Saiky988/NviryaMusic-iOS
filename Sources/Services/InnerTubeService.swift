import Foundation

enum InnerTubeError: LocalizedError {
    case invalidURL
    case httpError(Int)
    case noPlayableStream
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid request URL."
        case .httpError(let code): return "Server returned HTTP \(code)."
        case .noPlayableStream: return "No playable audio stream found for this track."
        case .decodingFailed: return "Failed to parse YouTube Music response."
        }
    }
}

struct YTClientProfile: Sendable {
    let clientName: String
    let clientVersion: String
    let clientId: String
    let userAgent: String
    let osName: String?
    let osVersion: String?
    let deviceMake: String?
    let deviceModel: String?
    let androidSdkVersion: String?
    let apiOrigin: String
    let apiFormatVersion: String
    let clientScreen: String?
    let platform: String?
    let ownVisitorId: Bool

    var isNativeApp: Bool { platform != nil }

    static let webRemix = YTClientProfile(
        clientName: "WEB_REMIX",
        clientVersion: "1.20260707.12.00",
        clientId: "67",
        userAgent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:140.0) Gecko/20100101 Firefox/140.0",
        osName: nil,
        osVersion: nil,
        deviceMake: nil,
        deviceModel: nil,
        androidSdkVersion: nil,
        apiOrigin: "https://music.youtube.com",
        apiFormatVersion: "1",
        clientScreen: nil,
        platform: nil,
        ownVisitorId: false
    )

    static let visionOS = YTClientProfile(
        clientName: "VISIONOS",
        clientVersion: "1.04",
        clientId: "101",
        userAgent: "com.google.visionos.youtube/1.04(RealityDevice17,1; U; CPU visionOS 26_6_0 like Mac OS X; US)",
        osName: "visionOS",
        osVersion: "26.6.0.23O770",
        deviceMake: "Apple",
        deviceModel: "RealityDevice17,1",
        androidSdkVersion: nil,
        apiOrigin: "https://www.youtube.com",
        apiFormatVersion: "2",
        clientScreen: "WATCH",
        platform: "MOBILE",
        ownVisitorId: true
    )

    static let ios = YTClientProfile(
        clientName: "IOS",
        clientVersion: "21.03.1",
        clientId: "5",
        userAgent: "com.google.ios.youtube/21.03.1 (iPhone16,2; U; CPU iOS 18_2 like Mac OS X;)",
        osName: "iOS",
        osVersion: "18.2.22C152",
        deviceMake: "Apple",
        deviceModel: "iPhone16,2",
        androidSdkVersion: nil,
        apiOrigin: "https://www.youtube.com",
        apiFormatVersion: "1",
        clientScreen: nil,
        platform: nil,
        ownVisitorId: false
    )

    static let ipadOS = YTClientProfile(
        clientName: "IOS",
        clientVersion: "21.03.3",
        clientId: "5",
        userAgent: "com.google.ios.youtube/21.03.3 (iPad7,6; U; CPU iPadOS 17_7_10 like Mac OS X; en-US)",
        osName: "iPadOS",
        osVersion: "17.7.10.21H450",
        deviceMake: "Apple",
        deviceModel: "iPad7,6",
        androidSdkVersion: nil,
        apiOrigin: "https://www.youtube.com",
        apiFormatVersion: "1",
        clientScreen: nil,
        platform: nil,
        ownVisitorId: false
    )

    static let androidVR = YTClientProfile(
        clientName: "ANDROID_VR",
        clientVersion: "1.61.48",
        clientId: "28",
        userAgent: "com.google.android.apps.youtube.vr.oculus/1.61.48 (Linux; U; Android 12; en_US; Quest 3; Build/SQ3A.220605.009.A1; Cronet/132.0.6808.3)",
        osName: "Android",
        osVersion: "12",
        deviceMake: "Oculus",
        deviceModel: "Quest 3",
        androidSdkVersion: "32",
        apiOrigin: "https://www.youtube.com",
        apiFormatVersion: "1",
        clientScreen: nil,
        platform: nil,
        ownVisitorId: false
    )

    static let androidNoSDK = YTClientProfile(
        clientName: "ANDROID",
        clientVersion: "21.26.364",
        clientId: "3",
        userAgent: "com.google.android.youtube/21.26.364 (Linux; U; Android 11) gzip",
        osName: "Android",
        osVersion: "11",
        deviceMake: nil,
        deviceModel: nil,
        androidSdkVersion: nil,
        apiOrigin: "https://www.youtube.com",
        apiFormatVersion: "1",
        clientScreen: nil,
        platform: nil,
        ownVisitorId: false
    )

    static let streamFallbackOrder: [YTClientProfile] = [
        .visionOS,
        .ios,
        .ipadOS,
        .androidVR,
        .androidNoSDK
    ]
}

private final class CachedStreamBox: NSObject {
    let info: StreamInfo
    init(_ info: StreamInfo) { self.info = info }
}

private final class CachedTracksBox: NSObject {
    let tracks: [Track]
    let timestamp: Date
    init(_ tracks: [Track]) {
        self.tracks = tracks
        self.timestamp = Date()
    }
}

actor InnerTubeService {
    static let shared = InnerTubeService()

    private let session: URLSession
    private let streamCache = NSCache<NSString, CachedStreamBox>()
    private let searchCache = NSCache<NSString, CachedTracksBox>()
    private var visitorDataByClient: [String: String] = [:]
    private var sharedVisitorData: String?

    private static let filterSong = "EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D"

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 45
        config.httpAdditionalHeaders = [
            "Accept": "application/json",
            "Accept-Language": "en-US,en;q=0.9"
        ]
        self.session = URLSession(configuration: config)
        self.streamCache.countLimit = 60
        self.searchCache.countLimit = 40
    }

    // MARK: - Home / Explore

    func fetchHomeSections() async throws -> [HomeSection] {
        var sections = (try? await browseSections(browseId: "FEmusic_home")) ?? []
        if sections.isEmpty {
            sections = (try? await browseSections(browseId: "FEmusic_explore")) ?? []
        }
        if sections.isEmpty {
            let trending = try await searchSongs(query: "top hits music 2026")
            if !trending.isEmpty {
                sections = [HomeSection(id: "trending", title: "Top Picks", tracks: trending)]
            }
        }
        return sections
    }

    private func browseSections(browseId: String) async throws -> [HomeSection] {
        let payload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData),
            "browseId": browseId
        ]
        let root = try await postJSON(
            client: .webRemix,
            endpoint: "browse",
            body: payload,
            visitor: sharedVisitorData
        )
        captureVisitorData(from: root)
        return extractHomeSections(from: root)
    }

    // MARK: - Search & Suggestions

    func searchSongs(query: String) async throws -> [Track] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let cacheKey = trimmed.lowercased() as NSString
        if let cached = searchCache.object(forKey: cacheKey),
           Date().timeIntervalSince(cached.timestamp) < 300 {
            return cached.tracks
        }

        let payload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData),
            "query": trimmed,
            "params": Self.filterSong
        ]
        let root = try await postJSON(
            client: .webRemix,
            endpoint: "search",
            body: payload,
            visitor: sharedVisitorData
        )
        captureVisitorData(from: root)

        let tracks = extractSearchTracks(from: root)
        if !tracks.isEmpty {
            searchCache.setObject(CachedTracksBox(tracks), forKey: cacheKey)
        }
        return tracks
    }

    func searchSuggestions(input: String) async -> [String] {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }

        let payload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData),
            "input": trimmed
        ]
        guard let root = try? await postJSON(
            client: .webRemix,
            endpoint: "music/get_search_suggestions",
            body: payload,
            visitor: sharedVisitorData
        ) else { return [] }

        var results: [String] = []
        guard let contents = root["contents"] as? [[String: Any]] else { return [] }
        for section in contents {
            guard let shelf = section["searchSuggestionsSectionRenderer"] as? [String: Any],
                  let items = shelf["contents"] as? [[String: Any]] else { continue }
            for item in items {
                if let renderer = item["searchSuggestionRenderer"] as? [String: Any],
                   let queryText = (renderer["navigationEndpoint"] as? [String: Any])
                    .flatMap({ $0["searchEndpoint"] as? [String: Any] })
                    .flatMap({ $0["query"] as? String }) {
                    if !results.contains(queryText) {
                        results.append(queryText)
                    }
                }
            }
        }
        return Array(results.prefix(8))
    }

    // MARK: - Radio / Up Next Queue

    func fetchRelatedQueue(videoId: String) async -> [Track] {
        let payload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData),
            "videoId": videoId,
            "playlistId": "RDAMVM\(videoId)",
            "isAudioOnly": true
        ]
        guard let root = try? await postJSON(
            client: .webRemix,
            endpoint: "next",
            body: payload,
            visitor: sharedVisitorData
        ) else { return [] }

        var tracks: [Track] = []
        var seen = Set<String>([videoId])
        collectPlaylistPanelTracks(from: root, seen: &seen, into: &tracks)
        return tracks
    }

    // MARK: - YouTube Music Native Lyrics Fallback

    func fetchYouTubeLyrics(videoId: String) async -> String? {
        let nextPayload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData),
            "videoId": videoId,
            "isAudioOnly": true
        ]
        guard let nextRoot = try? await postJSON(
            client: .webRemix,
            endpoint: "next",
            body: nextPayload,
            visitor: sharedVisitorData
        ),
        let lyricsBrowseId = findLyricsBrowseId(in: nextRoot) else {
            return nil
        }

        let browsePayload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData),
            "browseId": lyricsBrowseId
        ]
        guard let browseRoot = try? await postJSON(
            client: .webRemix,
            endpoint: "browse",
            body: browsePayload,
            visitor: sharedVisitorData
        ) else { return nil }

        return findLyricsDescriptionText(in: browseRoot)
    }

    private func findLyricsBrowseId(in node: Any) -> String? {
        if let dict = node as? [String: Any] {
            if let browseId = dict["browseId"] as? String, browseId.hasPrefix("MPLYt") {
                return browseId
            }
            for (_, value) in dict {
                if let found = findLyricsBrowseId(in: value) { return found }
            }
        } else if let array = node as? [Any] {
            for item in array {
                if let found = findLyricsBrowseId(in: item) { return found }
            }
        }
        return nil
    }

    private func findLyricsDescriptionText(in node: Any) -> String? {
        if let dict = node as? [String: Any] {
            if let shelf = dict["musicDescriptionShelfRenderer"] as? [String: Any],
               let text = extractRunsText(shelf["description"]),
               !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return text
            }
            for (_, value) in dict {
                if let found = findLyricsDescriptionText(in: value) { return found }
            }
        } else if let array = node as? [Any] {
            for item in array {
                if let found = findLyricsDescriptionText(in: item) { return found }
            }
        }
        return nil
    }

    // MARK: - Stream Resolution (Accurate Duration + 403 Refresh)

    func resolveStream(videoId: String, forceRefresh: Bool = false) async throws -> StreamInfo {
        let cacheKey = videoId as NSString
        if !forceRefresh,
           let cached = streamCache.object(forKey: cacheKey),
           cached.info.expiresAt > Date().addingTimeInterval(60) {
            return cached.info
        }

        var lastError: Error = InnerTubeError.noPlayableStream

        for client in YTClientProfile.streamFallbackOrder {
            do {
                let visitor: String?
                if client.ownVisitorId {
                    visitor = await resolveOwnVisitorId(for: client, forceMint: forceRefresh)
                } else {
                    visitor = sharedVisitorData
                }

                let payload: [String: Any] = [
                    "context": makeContext(for: client, visitor: visitor),
                    "videoId": videoId,
                    "contentCheckOk": true,
                    "racyCheckOk": true
                ]

                let root = try await postJSON(
                    client: client,
                    endpoint: "player",
                    body: payload,
                    visitor: visitor
                )

                if let playability = root["playabilityStatus"] as? [String: Any],
                   let status = playability["status"] as? String,
                   status != "OK" {
                    continue
                }

                if let info = extractAudioStream(from: root, clientName: client.clientName) {
                    streamCache.setObject(CachedStreamBox(info), forKey: cacheKey)
                    return info
                }
            } catch {
                lastError = error
            }
        }

        throw lastError
    }

    // MARK: - Networking Helpers

    private func resolveOwnVisitorId(for client: YTClientProfile, forceMint: Bool) async -> String? {
        if !forceMint, let cached = visitorDataByClient[client.clientName] {
            return cached
        }
        let payload: [String: Any] = [
            "context": makeContext(for: client, visitor: nil)
        ]
        guard let root = try? await postJSON(
            client: client,
            endpoint: "visitor_id",
            body: payload,
            visitor: nil
        ),
        let responseContext = root["responseContext"] as? [String: Any],
        let visitor = responseContext["visitorData"] as? String,
        !visitor.isEmpty else {
            return visitorDataByClient[client.clientName]
        }
        visitorDataByClient[client.clientName] = visitor
        return visitor
    }

    private func makeContext(for client: YTClientProfile, visitor: String?) -> [String: Any] {
        let locale = Locale.current
        let gl = locale.region?.identifier ?? "US"
        let hl = locale.language.languageCode?.identifier ?? "en"

        var clientDict: [String: Any] = [
            "clientName": client.clientName,
            "clientVersion": client.clientVersion,
            "gl": gl,
            "hl": hl
        ]
        if let osName = client.osName { clientDict["osName"] = osName }
        if let osVersion = client.osVersion { clientDict["osVersion"] = osVersion }
        if let deviceMake = client.deviceMake { clientDict["deviceMake"] = deviceMake }
        if let deviceModel = client.deviceModel { clientDict["deviceModel"] = deviceModel }
        if let sdk = client.androidSdkVersion { clientDict["androidSdkVersion"] = sdk }
        if let screen = client.clientScreen {
            clientDict["clientScreen"] = screen
            clientDict["utcOffsetMinutes"] = 0
        }
        if let platform = client.platform { clientDict["platform"] = platform }
        if let visitor, !visitor.isEmpty { clientDict["visitorData"] = visitor }

        return [
            "client": clientDict,
            "user": [:]
        ]
    }

    private func postJSON(
        client: YTClientProfile,
        endpoint: String,
        body: [String: Any],
        visitor: String?
    ) async throws -> [String: Any] {
        guard let url = URL(string: "\(client.apiOrigin)/youtubei/v1/\(endpoint)?prettyPrint=false") else {
            throw InnerTubeError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(client.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(client.apiFormatVersion, forHTTPHeaderField: "X-Goog-Api-Format-Version")
        request.setValue(client.clientId, forHTTPHeaderField: "X-YouTube-Client-Name")
        request.setValue(client.clientVersion, forHTTPHeaderField: "X-YouTube-Client-Version")

        if !client.isNativeApp {
            request.setValue(client.apiOrigin, forHTTPHeaderField: "X-Origin")
            request.setValue("\(client.apiOrigin)/", forHTTPHeaderField: "Referer")
        }
        if let visitor, !visitor.isEmpty {
            request.setValue(visitor, forHTTPHeaderField: "X-Goog-Visitor-Id")
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw InnerTubeError.decodingFailed
        }
        guard (200...299).contains(http.statusCode) else {
            throw InnerTubeError.httpError(http.statusCode)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw InnerTubeError.decodingFailed
        }
        return json
    }

    private func captureVisitorData(from root: [String: Any]) {
        if sharedVisitorData == nil,
           let ctx = root["responseContext"] as? [String: Any],
           let visitor = ctx["visitorData"] as? String,
           !visitor.isEmpty {
            sharedVisitorData = visitor
        }
    }

    // MARK: - Stream Extraction

    private func extractAudioStream(from root: [String: Any], clientName: String) -> StreamInfo? {
        guard let streamingData = root["streamingData"] as? [String: Any] else { return nil }
        let expiresIn = Double((streamingData["expiresInSeconds"] as? String) ?? "") ?? 18000
        let expiresAt = Date().addingTimeInterval(min(expiresIn, 18000))
        let videoDetails = root["videoDetails"] as? [String: Any]
        let videoDetailsDuration = videoDetails
            .flatMap { $0["lengthSeconds"] as? String }
            .flatMap(Int.init)
        let bestPlayerArtwork: String? = {
            guard let thumbObj = videoDetails?["thumbnail"] as? [String: Any],
                  let list = thumbObj["thumbnails"] as? [[String: Any]] else { return nil }
            return list.max { lhs, rhs in
                let lw = (lhs["width"] as? Int ?? 0) * (lhs["height"] as? Int ?? 0)
                let rw = (rhs["width"] as? Int ?? 0) * (rhs["height"] as? Int ?? 0)
                return lw < rw
            }?["url"] as? String
        }()

        let adaptive = (streamingData["adaptiveFormats"] as? [[String: Any]]) ?? []
        let muxed = (streamingData["formats"] as? [[String: Any]]) ?? []

        let audioMP4 = adaptive
            .filter { format in
                guard let urlStr = format["url"] as? String, !urlStr.isEmpty,
                      let mime = format["mimeType"] as? String else { return false }
                let lower = mime.lowercased()
                return lower.contains("audio/mp4") || (lower.contains("audio/") && lower.contains("mp4a"))
            }
            .sorted { ($0["bitrate"] as? Int ?? 0) > ($1["bitrate"] as? Int ?? 0) }

        if let best = audioMP4.first,
           let urlStr = best["url"] as? String,
           let url = URL(string: urlStr) {
            let approxSec = (best["approxDurationMs"] as? String).flatMap(Double.init).map { Int($0 / 1000.0) }
            return StreamInfo(
                url: url,
                clientName: clientName,
                mimeType: (best["mimeType"] as? String) ?? "audio/mp4",
                bitrate: (best["bitrate"] as? Int) ?? 128_000,
                expiresAt: expiresAt,
                durationSeconds: videoDetailsDuration ?? approxSec,
                artworkURL: bestPlayerArtwork
            )
        }

        if let hlsStr = streamingData["hlsManifestUrl"] as? String,
           let hlsURL = URL(string: hlsStr) {
            return StreamInfo(
                url: hlsURL,
                clientName: clientName,
                mimeType: "application/vnd.apple.mpegurl",
                bitrate: 128_000,
                expiresAt: expiresAt,
                durationSeconds: videoDetailsDuration,
                artworkURL: bestPlayerArtwork
            )
        }

        let mp4Muxed = muxed
            .filter { format in
                guard let urlStr = format["url"] as? String, !urlStr.isEmpty,
                      let mime = format["mimeType"] as? String else { return false }
                return mime.lowercased().contains("mp4")
            }
            .sorted { ($0["bitrate"] as? Int ?? 0) > ($1["bitrate"] as? Int ?? 0) }

        if let best = mp4Muxed.first,
           let urlStr = best["url"] as? String,
           let url = URL(string: urlStr) {
            return StreamInfo(
                url: url,
                clientName: clientName,
                mimeType: (best["mimeType"] as? String) ?? "video/mp4",
                bitrate: (best["bitrate"] as? Int) ?? 128_000,
                expiresAt: expiresAt,
                durationSeconds: videoDetailsDuration,
                artworkURL: bestPlayerArtwork
            )
        }

        return nil
    }

    // MARK: - JSON Parsing (Home, Search, Queue)

    private func extractHomeSections(from root: [String: Any]) -> [HomeSection] {
        var sections: [HomeSection] = []
        collectCarouselSections(from: root, into: &sections)
        return sections.filter { !$0.tracks.isEmpty }
    }

    private func collectCarouselSections(from node: Any, into sections: inout [HomeSection]) {
        if let dict = node as? [String: Any] {
            if let carousel = dict["musicCarouselShelfRenderer"] as? [String: Any] {
                let title = ((carousel["header"] as? [String: Any])?["musicCarouselShelfBasicHeaderRenderer"] as? [String: Any])
                    .flatMap { extractRunsText($0["title"]) } ?? "Recommended"
                var tracks: [Track] = []
                var seen = Set<String>()
                if let contents = carousel["contents"] as? [[String: Any]] {
                    for item in contents {
                        if let listRenderer = item["musicResponsiveListItemRenderer"] as? [String: Any],
                           let track = parseResponsiveListItem(listRenderer),
                           seen.insert(track.id).inserted {
                            tracks.append(track)
                        } else if let twoRow = item["musicTwoRowItemRenderer"] as? [String: Any],
                                  let track = parseTwoRowItem(twoRow),
                                  seen.insert(track.id).inserted {
                            tracks.append(track)
                        }
                    }
                }
                if !tracks.isEmpty {
                    sections.append(HomeSection(id: "\(title)_\(sections.count)", title: title, tracks: tracks))
                }
                return
            }
            for (_, value) in dict {
                collectCarouselSections(from: value, into: &sections)
            }
        } else if let array = node as? [Any] {
            for item in array {
                collectCarouselSections(from: item, into: &sections)
            }
        }
    }

    private func extractSearchTracks(from root: [String: Any]) -> [Track] {
        var tracks: [Track] = []
        var seen = Set<String>()
        collectResponsiveListItems(from: root, seen: &seen, into: &tracks)
        return tracks
    }

    private func collectResponsiveListItems(from node: Any, seen: inout Set<String>, into tracks: inout [Track]) {
        if let dict = node as? [String: Any] {
            if let renderer = dict["musicResponsiveListItemRenderer"] as? [String: Any] {
                if let track = parseResponsiveListItem(renderer), seen.insert(track.id).inserted {
                    tracks.append(track)
                }
                return
            }
            for (_, value) in dict {
                collectResponsiveListItems(from: value, seen: &seen, into: &tracks)
            }
        } else if let array = node as? [Any] {
            for item in array {
                collectResponsiveListItems(from: item, seen: &seen, into: &tracks)
            }
        }
    }

    private func collectPlaylistPanelTracks(from node: Any, seen: inout Set<String>, into tracks: inout [Track]) {
        if let dict = node as? [String: Any] {
            if let renderer = dict["playlistPanelVideoRenderer"] as? [String: Any] {
                if let videoId = renderer["videoId"] as? String,
                   !videoId.isEmpty,
                   seen.insert(videoId).inserted {
                    let title = extractRunsText(renderer["title"]) ?? "Unknown Title"
                    let subtitleParts = extractRunsList(renderer["longBylineText"])
                    let artist = subtitleParts.first ?? "Unknown Artist"
                    let duration = parseDuration(extractRunsText(renderer["lengthText"]))
                    let thumb = extractBestThumbnail(from: renderer["thumbnail"])
                    tracks.append(Track(
                        id: videoId,
                        title: title,
                        artist: artist,
                        album: subtitleParts.count > 1 ? subtitleParts[1] : nil,
                        durationSeconds: duration,
                        thumbnailURL: thumb
                    ))
                }
                return
            }
            for (_, value) in dict {
                collectPlaylistPanelTracks(from: value, seen: &seen, into: &tracks)
            }
        } else if let array = node as? [Any] {
            for item in array {
                collectPlaylistPanelTracks(from: item, seen: &seen, into: &tracks)
            }
        }
    }

    private func parseResponsiveListItem(_ renderer: [String: Any]) -> Track? {
        guard let videoId = extractVideoId(from: renderer), !videoId.isEmpty else { return nil }
        guard let flexColumns = renderer["flexColumns"] as? [[String: Any]], !flexColumns.isEmpty else { return nil }

        let title = flexColumnRuns(flexColumns[0]).joined()
        guard !title.isEmpty else { return nil }

        var artist = "Unknown Artist"
        var album: String?
        var durationSeconds: Int?

        if flexColumns.count > 1 {
            let parts = flexColumnRuns(flexColumns[1]).filter { $0 != " • " && $0 != "•" && !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            var meta: [String] = []
            for part in parts {
                if let parsed = parseDuration(part) {
                    durationSeconds = parsed
                } else if part.lowercased() != "song" && part.lowercased() != "video" && !part.lowercased().contains("plays") {
                    meta.append(part)
                }
            }
            if let first = meta.first { artist = first }
            if meta.count > 1 { album = meta[1] }
        }

        if durationSeconds == nil, let fixedColumns = renderer["fixedColumns"] as? [[String: Any]] {
            for col in fixedColumns {
                if let text = (col["musicResponsiveListItemFixedColumnRenderer"] as? [String: Any])
                    .flatMap({ extractRunsText($0["text"]) }),
                   let parsed = parseDuration(text) {
                    durationSeconds = parsed
                    break
                }
            }
        }

        let thumb = extractBestThumbnail(from: (renderer["thumbnail"] as? [String: Any])?["musicThumbnailRenderer"])
        return Track(
            id: videoId,
            title: title,
            artist: artist,
            album: album,
            durationSeconds: durationSeconds,
            thumbnailURL: thumb
        )
    }

    private func parseTwoRowItem(_ renderer: [String: Any]) -> Track? {
        guard let nav = renderer["navigationEndpoint"] as? [String: Any],
              let watch = nav["watchEndpoint"] as? [String: Any],
              let videoId = watch["videoId"] as? String,
              !videoId.isEmpty else { return nil }

        guard let title = extractRunsText(renderer["title"]), !title.isEmpty else { return nil }
        let subtitleParts = extractRunsList(renderer["subtitle"]).filter { $0 != " • " && $0 != "•" && $0.lowercased() != "song" }
        let artist = subtitleParts.first ?? "Unknown Artist"
        let thumb = extractBestThumbnail(from: (renderer["thumbnailRenderer"] as? [String: Any])?["musicThumbnailRenderer"])

        return Track(
            id: videoId,
            title: title,
            artist: artist,
            album: nil,
            durationSeconds: nil,
            thumbnailURL: thumb
        )
    }

    private func extractVideoId(from renderer: [String: Any]) -> String? {
        if let playlistItemData = renderer["playlistItemData"] as? [String: Any],
           let videoId = playlistItemData["videoId"] as? String {
            return videoId
        }
        if let overlay = renderer["overlay"] as? [String: Any],
           let thumbOverlay = overlay["musicItemThumbnailOverlayRenderer"] as? [String: Any],
           let content = thumbOverlay["content"] as? [String: Any],
           let playBtn = content["musicPlayButtonRenderer"] as? [String: Any],
           let nav = playBtn["playNavigationEndpoint"] as? [String: Any],
           let watch = nav["watchEndpoint"] as? [String: Any],
           let videoId = watch["videoId"] as? String {
            return videoId
        }
        if let flexColumns = renderer["flexColumns"] as? [[String: Any]],
           let first = flexColumns.first?["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
           let text = first["text"] as? [String: Any],
           let runs = text["runs"] as? [[String: Any]],
           let nav = runs.first?["navigationEndpoint"] as? [String: Any],
           let watch = nav["watchEndpoint"] as? [String: Any],
           let videoId = watch["videoId"] as? String {
            return videoId
        }
        return nil
    }

    private func flexColumnRuns(_ column: [String: Any]) -> [String] {
        guard let col = column["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any] else { return [] }
        return extractRunsList(col["text"])
    }

    private func extractRunsList(_ node: Any?) -> [String] {
        guard let dict = node as? [String: Any],
              let runs = dict["runs"] as? [[String: Any]] else { return [] }
        return runs.compactMap { $0["text"] as? String }
    }

    private func extractRunsText(_ node: Any?) -> String? {
        let joined = extractRunsList(node).joined()
        return joined.isEmpty ? nil : joined
    }

    private func extractBestThumbnail(from node: Any?) -> String? {
        guard let dict = node as? [String: Any] else { return nil }
        let thumbnails: [[String: Any]]?
        if let nested = dict["thumbnail"] as? [String: Any] {
            thumbnails = nested["thumbnails"] as? [[String: Any]]
        } else {
            thumbnails = dict["thumbnails"] as? [[String: Any]]
        }
        return thumbnails?.last?["url"] as? String
    }

    private func parseDuration(_ raw: String?) -> Int? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let components = trimmed.split(separator: ":").compactMap { Int($0) }
        guard components.count == 2 || components.count == 3 else { return nil }
        if components.count == 2 {
            return components[0] * 60 + components[1]
        }
        return components[0] * 3600 + components[1] * 60 + components[2]
    }
}
