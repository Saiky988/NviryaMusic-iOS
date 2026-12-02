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

private final class CachedSearchBox: NSObject {
    let items: [SearchResultItem]
    let timestamp: Date
    init(_ items: [SearchResultItem]) {
        self.items = items
        self.timestamp = Date()
    }
}

actor InnerTubeService {
    static let shared = InnerTubeService()

    private let session: URLSession
    private let streamCache = NSCache<NSString, CachedStreamBox>()
    private let searchCache = NSCache<NSString, CachedSearchBox>()
    private var visitorDataByClient: [String: String] = [:]
    private var sharedVisitorData: String?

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
        self.searchCache.countLimit = 50
    }

    // MARK: - Home Feed (Chips + Multi-Layout Sections + Continuation)

    func fetchHomeFeed(params: String? = nil, continuation: String? = nil) async throws -> HomeFeedResult {
        var payload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData)
        ]
        if let continuation, !continuation.isEmpty {
            payload["continuation"] = continuation
        } else {
            payload["browseId"] = "FEmusic_home"
            if let params, !params.isEmpty {
                payload["params"] = params
            }
        }

        let root = try await postJSON(
            client: .webRemix,
            endpoint: "browse",
            body: payload,
            visitor: sharedVisitorData
        )
        captureVisitorData(from: root)

        let chips = extractMoodChips(from: root)
        var sections: [BrowseSection] = []
        collectBrowseSections(from: root, into: &sections)
        let nextToken = findContinuationToken(in: root)

        return HomeFeedResult(
            chips: chips,
            sections: sections.filter { !$0.items.isEmpty || !$0.moodCategories.isEmpty },
            continuation: nextToken
        )
    }

    // MARK: - Explore / Discover Feed

    func fetchExploreFeed() async throws -> ExploreFeedResult {
        let explorePayload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData),
            "browseId": "FEmusic_explore"
        ]
        let root = try await postJSON(
            client: .webRemix,
            endpoint: "browse",
            body: explorePayload,
            visitor: sharedVisitorData
        )
        captureVisitorData(from: root)

        let quickNavs = extractExploreQuickNavs(from: root)
        var sections: [BrowseSection] = []
        collectBrowseSections(from: root, into: &sections)

        // Enrich Discover concurrently with New Releases & Charts so the page is rich and complete
        async let newReleases = try? fetchCategoryFeed(browseId: "FEmusic_new_releases")
        async let charts = try? fetchCategoryFeed(browseId: "FEmusic_charts")
        let extra = ((await newReleases) ?? []) + ((await charts) ?? [])

        var seenTitles = Set(sections.map { $0.title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) })
        for sec in extra {
            let key = sec.title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            if seenTitles.insert(key).inserted {
                sections.append(sec)
            }
        }

        return ExploreFeedResult(
            quickNavs: quickNavs,
            sections: sections.filter { !$0.items.isEmpty || !$0.moodCategories.isEmpty }
        )
    }

    func fetchCategoryFeed(browseId: String, params: String? = nil) async throws -> [BrowseSection] {
        var payload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData),
            "browseId": browseId
        ]
        if let params, !params.isEmpty {
            payload["params"] = params
        }
        let root = try await postJSON(
            client: .webRemix,
            endpoint: "browse",
            body: payload,
            visitor: sharedVisitorData
        )
        captureVisitorData(from: root)

        var sections: [BrowseSection] = []
        collectBrowseSections(from: root, into: &sections)
        let filtered = sections.filter { !$0.items.isEmpty || !$0.moodCategories.isEmpty }
        if filtered.count == 1, let only = filtered.first {
            if only.layout == .fourRowSongs || only.layout == .rankedSongs {
                return [BrowseSection(
                    id: only.id,
                    title: only.title == "Songs" ? "" : only.title,
                    strapline: only.strapline,
                    layout: .verticalList,
                    items: only.items
                )]
            }
            if only.layout == .carousel {
                return [BrowseSection(
                    id: only.id,
                    title: "",
                    strapline: only.strapline,
                    layout: .verticalGrid,
                    items: only.items
                )]
            }
        }
        return filtered
    }

    // MARK: - Album & Playlist Detail

    func fetchAlbumOrPlaylist(browseId: String) async throws -> AlbumDetail {
        let normalizedId: String
        if browseId.hasPrefix("PL") || browseId.hasPrefix("RDCLAK") || browseId.hasPrefix("OLAK") {
            normalizedId = "VL" + browseId
        } else {
            normalizedId = browseId
        }

        let payload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData),
            "browseId": normalizedId
        ]
        let root = try await postJSON(
            client: .webRemix,
            endpoint: "browse",
            body: payload,
            visitor: sharedVisitorData
        )
        captureVisitorData(from: root)

        let header = extractAlbumHeader(from: root)
        let isPlaylist = normalizedId.hasPrefix("VL")
        var rawTracks: [Track] = []
        var seen = Set<String>()
        collectTracksFromNode(
            root,
            fallbackArtist: header.artistName,
            fallbackAlbum: isPlaylist ? nil : header.title,
            fallbackAlbumId: isPlaylist ? nil : normalizedId,
            fallbackThumbnail: header.thumbnailURL,
            seen: &seen,
            into: &rawTracks
        )

        return AlbumDetail(
            browseId: normalizedId,
            title: header.title.isEmpty ? "Album" : header.title,
            subtitle: header.subtitle,
            artistName: header.artistName,
            artistId: header.artistId,
            year: header.year,
            trackCountText: header.trackCountText ?? (rawTracks.isEmpty ? nil : "\(rawTracks.count) songs"),
            thumbnailURL: header.thumbnailURL ?? rawTracks.first?.thumbnailURL,
            description: header.description,
            isPlaylist: isPlaylist,
            tracks: rawTracks
        )
    }

    // MARK: - Artist Detail

    func fetchArtist(browseId: String) async throws -> ArtistDetail {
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

        let header = extractArtistHeader(from: root)
        var allSections: [BrowseSection] = []
        collectBrowseSections(from: root, into: &allSections)

        var topSongs: [Track] = []
        var remainingSections: [BrowseSection] = []

        for section in allSections {
            let lower = section.title.lowercased()
            if topSongs.isEmpty && (lower.contains("song") || lower.contains("bài hát")) && !section.tracks.isEmpty {
                topSongs = section.tracks
            } else if !section.items.isEmpty {
                remainingSections.append(section)
            }
        }

        if topSongs.isEmpty {
            var seen = Set<String>()
            collectTracksFromNode(
                root,
                fallbackArtist: header.name,
                fallbackAlbum: nil,
                fallbackAlbumId: nil,
                fallbackThumbnail: header.thumbnailURL,
                seen: &seen,
                into: &topSongs
            )
            topSongs = Array(topSongs.prefix(10))
        }

        return ArtistDetail(
            browseId: browseId,
            name: header.name.isEmpty ? "Artist" : header.name,
            subscribers: header.subscribers,
            description: header.description,
            thumbnailURL: header.thumbnailURL,
            topSongs: topSongs,
            sections: remainingSections
        )
    }

    // MARK: - Multi-Filter Search & Suggestions

    func search(query: String, filter: SearchFilter = .all) async throws -> [SearchResultItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let cacheKey = "\(filter.rawValue)::\(trimmed.lowercased())" as NSString
        if let cached = searchCache.object(forKey: cacheKey),
           Date().timeIntervalSince(cached.timestamp) < 300 {
            return cached.items
        }

        var payload: [String: Any] = [
            "context": makeContext(for: .webRemix, visitor: sharedVisitorData),
            "query": trimmed
        ]
        if let params = filter.innerTubeParams {
            payload["params"] = params
        }

        let root = try await postJSON(
            client: .webRemix,
            endpoint: "search",
            body: payload,
            visitor: sharedVisitorData
        )
        captureVisitorData(from: root)

        let items = extractSearchResults(from: root, filter: filter)
        if !items.isEmpty {
            searchCache.setObject(CachedSearchBox(items), forKey: cacheKey)
        }
        return items
    }

    func searchSongs(query: String) async throws -> [Track] {
        let items = try await search(query: query, filter: .songs)
        return items.compactMap(\.track)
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

    // MARK: - Mood Chips & Quick Navs

    private func extractMoodChips(from node: Any) -> [MoodChip] {
        var chips: [MoodChip] = []
        findMoodChips(in: node, into: &chips)
        return chips
    }

    private func findMoodChips(in node: Any, into chips: inout [MoodChip]) {
        if let dict = node as? [String: Any] {
            if let cloud = dict["chipCloudRenderer"] as? [String: Any],
               let rawChips = cloud["chips"] as? [[String: Any]] {
                for (idx, item) in rawChips.enumerated() {
                    guard let chip = item["chipCloudChipRenderer"] as? [String: Any],
                          let title = extractRunsText(chip["text"]),
                          !title.isEmpty,
                          let nav = chip["navigationEndpoint"] as? [String: Any],
                          let browse = nav["browseEndpoint"] as? [String: Any],
                          let browseId = browse["browseId"] as? String else { continue }
                    let params = browse["params"] as? String
                    let isSelected = (chip["isSelected"] as? Bool) ?? false
                    chips.append(MoodChip(
                        id: "\(idx)_\(title)",
                        title: title,
                        browseId: browseId,
                        params: params,
                        isSelected: isSelected
                    ))
                }
                if !chips.isEmpty { return }
            }
            for (_, value) in dict {
                findMoodChips(in: value, into: &chips)
                if !chips.isEmpty { return }
            }
        } else if let array = node as? [Any] {
            for item in array {
                findMoodChips(in: item, into: &chips)
                if !chips.isEmpty { return }
            }
        }
    }

    private func extractExploreQuickNavs(from node: Any) -> [ExploreQuickNav] {
        var navs: [ExploreQuickNav] = []
        findQuickNavs(in: node, into: &navs)
        return navs
    }

    private func findQuickNavs(in node: Any, into navs: inout [ExploreQuickNav]) {
        if let dict = node as? [String: Any] {
            if let grid = dict["gridRenderer"] as? [String: Any],
               let items = grid["items"] as? [[String: Any]] {
                for item in items {
                    guard let btn = item["musicNavigationButtonRenderer"] as? [String: Any],
                          let title = extractRunsText(btn["buttonText"]),
                          let cmd = btn["clickCommand"] as? [String: Any],
                          let browse = cmd["browseEndpoint"] as? [String: Any],
                          let browseId = browse["browseId"] as? String else { continue }
                    let iconType = ((btn["iconStyle"] as? [String: Any])?["icon"] as? [String: Any])?["iconType"] as? String ?? ""
                    let sfSymbol: String = {
                        switch iconType {
                        case "MUSIC_NEW_RELEASE": return "sparkles"
                        case "TRENDING_UP": return "chart.line.uptrend.xyaxis"
                        case "STICKER_EMOTICON": return "theatermasks"
                        default:
                            if browseId.contains("new_releases") { return "sparkles" }
                            if browseId.contains("charts") { return "chart.line.uptrend.xyaxis" }
                            return "square.grid.2x2"
                        }
                    }()
                    navs.append(ExploreQuickNav(
                        id: browseId,
                        title: title,
                        browseId: browseId,
                        iconName: sfSymbol
                    ))
                }
                if !navs.isEmpty { return }
            }
            for (_, value) in dict {
                findQuickNavs(in: value, into: &navs)
                if !navs.isEmpty { return }
            }
        } else if let array = node as? [Any] {
            for item in array {
                findQuickNavs(in: item, into: &navs)
                if !navs.isEmpty { return }
            }
        }
    }

    private func findContinuationToken(in node: Any) -> String? {
        if let dict = node as? [String: Any] {
            if let next = dict["nextContinuationData"] as? [String: Any],
               let token = next["continuation"] as? String, !token.isEmpty {
                return token
            }
            for (_, value) in dict {
                if let found = findContinuationToken(in: value) { return found }
            }
        } else if let array = node as? [Any] {
            for item in array {
                if let found = findContinuationToken(in: item) { return found }
            }
        }
        return nil
    }

    // MARK: - Universal Browse Section Parser

    private func collectBrowseSections(from node: Any, into sections: inout [BrowseSection]) {
        if let dict = node as? [String: Any] {
            if let carousel = dict["musicCarouselShelfRenderer"] as? [String: Any] {
                if let section = parseCarouselShelf(carousel, index: sections.count) {
                    sections.append(section)
                }
                return
            }
            if let shelf = (dict["musicShelfRenderer"] as? [String: Any])
                ?? (dict["musicPlaylistShelfRenderer"] as? [String: Any]) {
                if let section = parseMusicShelf(shelf, index: sections.count) {
                    sections.append(section)
                }
                return
            }
            if let grid = dict["gridRenderer"] as? [String: Any],
               let rawItems = grid["items"] as? [[String: Any]] {
                let gridHeader = (grid["header"] as? [String: Any])?["gridHeaderRenderer"] as? [String: Any]
                let title = extractRunsText(gridHeader?["title"]) ?? ""
                var items: [BrowseItem] = []
                var moodCats: [MoodCategory] = []
                for raw in rawItems {
                    if let twoRow = raw["musicTwoRowItemRenderer"] as? [String: Any],
                       let parsed = parseTwoRowItem(twoRow) {
                        items.append(parsed)
                    } else if let responsive = raw["musicResponsiveListItemRenderer"] as? [String: Any],
                              let parsed = parseResponsiveBrowseItem(responsive) {
                        items.append(parsed)
                    } else if let navBtn = raw["musicNavigationButtonRenderer"] as? [String: Any],
                              let cat = parseMoodCategory(navBtn) {
                        moodCats.append(cat)
                    }
                }
                if !moodCats.isEmpty {
                    // Only treat as mood category grid if it has a header title (not the Explore top quickNavs)
                    if !title.isEmpty {
                        sections.append(BrowseSection(
                            id: "grid_\(sections.count)_\(title)",
                            title: title,
                            layout: .moodCategories,
                            moodCategories: moodCats
                        ))
                    }
                } else if !items.isEmpty {
                    sections.append(BrowseSection(
                        id: "grid_\(sections.count)_\(title.isEmpty ? "all" : title)",
                        title: title,
                        layout: .verticalGrid,
                        items: items
                    ))
                }
                return
            }
            for (_, value) in dict {
                collectBrowseSections(from: value, into: &sections)
            }
        } else if let array = node as? [Any] {
            for item in array {
                collectBrowseSections(from: item, into: &sections)
            }
        }
    }

    private func parseCarouselShelf(_ carousel: [String: Any], index: Int) -> BrowseSection? {
        let headerObj = (carousel["header"] as? [String: Any])?["musicCarouselShelfBasicHeaderRenderer"] as? [String: Any]
        let title = extractRunsText(headerObj?["title"]) ?? "Discover"
        let strapline = extractRunsText(headerObj?["strapline"])

        let moreEndpoint = ((headerObj?["moreContentButton"] as? [String: Any])?["buttonRenderer"] as? [String: Any])?["navigationEndpoint"] as? [String: Any]
        let moreBrowse = moreEndpoint?["browseEndpoint"] as? [String: Any]
        let moreBrowseId = moreBrowse?["browseId"] as? String
        let moreParams = moreBrowse?["params"] as? String

        let numPerCol = Int((carousel["numItemsPerColumn"] as? String) ?? "") ?? 1
        guard let contents = carousel["contents"] as? [[String: Any]] else { return nil }

        var items: [BrowseItem] = []
        var moodCats: [MoodCategory] = []
        var seen = Set<String>()
        var hasRanks = false
        var wideCount = 0

        for entry in contents {
            if let navBtn = entry["musicNavigationButtonRenderer"] as? [String: Any],
               let cat = parseMoodCategory(navBtn) {
                moodCats.append(cat)
            } else if let responsive = entry["musicResponsiveListItemRenderer"] as? [String: Any],
                      let parsed = parseResponsiveBrowseItem(responsive) {
                if seen.insert(parsed.id).inserted {
                    if parsed.rank != nil { hasRanks = true }
                    items.append(parsed)
                }
            } else if let twoRow = entry["musicTwoRowItemRenderer"] as? [String: Any],
                      let parsed = parseTwoRowItem(twoRow) {
                if seen.insert(parsed.id).inserted {
                    if parsed.isWide { wideCount += 1 }
                    items.append(parsed)
                }
            }
        }

        if !moodCats.isEmpty {
            return BrowseSection(
                id: "mood_\(index)_\(title)",
                title: title,
                strapline: strapline,
                layout: .moodCategories,
                moodCategories: moodCats,
                moreBrowseId: moreBrowseId,
                moreParams: moreParams
            )
        }

        guard !items.isEmpty else { return nil }

        let layout: BrowseSectionLayout = {
            let hasTracks = items.contains(where: { $0.track != nil })
            if hasRanks && hasTracks { return .rankedSongs }
            if numPerCol >= 3 && items.allSatisfy({ $0.track != nil }) { return .fourRowSongs }
            if wideCount > items.count / 2 { return .wideVideos }
            return .carousel
        }()

        return BrowseSection(
            id: "sec_\(index)_\(title)",
            title: title,
            strapline: strapline,
            layout: layout,
            items: items,
            moreBrowseId: moreBrowseId,
            moreParams: moreParams
        )
    }

    private func parseMusicShelf(_ shelf: [String: Any], index: Int) -> BrowseSection? {
        let title = extractRunsText(shelf["title"]) ?? "Songs"
        guard let contents = shelf["contents"] as? [[String: Any]] else { return nil }
        var items: [BrowseItem] = []
        var seen = Set<String>()
        var hasRanks = false

        for entry in contents {
            if let responsive = entry["musicResponsiveListItemRenderer"] as? [String: Any],
               let parsed = parseResponsiveBrowseItem(responsive) {
                if seen.insert(parsed.id).inserted {
                    if parsed.rank != nil { hasRanks = true }
                    items.append(parsed)
                }
            }
        }
        guard !items.isEmpty else { return nil }
        return BrowseSection(
            id: "shelf_\(index)_\(title)",
            title: title,
            layout: hasRanks ? .rankedSongs : .fourRowSongs,
            items: items
        )
    }

    private func parseMoodCategory(_ navBtn: [String: Any]) -> MoodCategory? {
        guard let title = extractRunsText(navBtn["buttonText"]), !title.isEmpty,
              let cmd = navBtn["clickCommand"] as? [String: Any],
              let browse = cmd["browseEndpoint"] as? [String: Any],
              let browseId = browse["browseId"] as? String else { return nil }
        let params = browse["params"] as? String
        let stripeColor: UInt32? = {
            if let num = (navBtn["solid"] as? [String: Any])?["leftStripeColor"] as? NSNumber {
                return num.uint32Value
            }
            return nil
        }()
        return MoodCategory(
            id: "\(browseId)_\(params ?? title)",
            title: title,
            browseId: browseId,
            params: params,
            accentColorValue: stripeColor
        )
    }

    // MARK: - Item Parsers (Responsive List Item & Two-Row Card)

    private func parseResponsiveBrowseItem(_ dict: [String: Any]) -> BrowseItem? {
        guard let flexCols = dict["flexColumns"] as? [[String: Any]], !flexCols.isEmpty else { return nil }

        let col0Runs = extractFlexColumnRuns(flexCols[0])
        let title = col0Runs.compactMap { $0["text"] as? String }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }

        let col1Runs = flexCols.count > 1 ? extractFlexColumnRuns(flexCols[1]) : []
        let col2Runs = flexCols.count > 2 ? extractFlexColumnRuns(flexCols[2]) : []

        let subtitle = col1Runs.compactMap { $0["text"] as? String }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        let thumbnail = extractBestThumbnail(dict["thumbnail"])

        let rank: Int? = {
            if let custom = (dict["customIndexColumn"] as? [String: Any])?["musicCustomIndexColumnRenderer"] as? [String: Any],
               let txt = extractRunsText(custom["text"]),
               let n = Int(txt.trimmingCharacters(in: .whitespacesAndNewlines)) {
                return n
            }
            return nil
        }()

        // Check if this item is a song/video (has a videoId)
        if let videoId = findVideoId(in: dict), !videoId.isEmpty {
            let parsedMeta = extractArtistAlbumDuration(col1Runs: col1Runs, col2Runs: col2Runs, fixedCols: dict["fixedColumns"])
            let track = Track(
                id: videoId,
                title: title,
                artist: parsedMeta.artist,
                album: parsedMeta.album,
                durationSeconds: parsedMeta.duration,
                thumbnailURL: thumbnail,
                albumId: parsedMeta.albumId,
                artistId: parsedMeta.artistId,
                rank: rank
            )
            return BrowseItem(
                id: "song_\(videoId)",
                title: title,
                subtitle: parsedMeta.artist,
                thumbnailURL: thumbnail,
                kind: .song(track),
                rank: rank
            )
        }

        // Otherwise check navigationEndpoint for Album / Artist / Playlist
        if let nav = dict["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any],
           let browseId = browse["browseId"] as? String {
            let kind = classifyBrowseEndpoint(browseId: browseId, browseEndpoint: browse)
            return BrowseItem(
                id: "browse_\(browseId)",
                title: title,
                subtitle: subtitle,
                thumbnailURL: thumbnail,
                kind: kind,
                rank: rank
            )
        }

        return nil
    }

    private func parseTwoRowItem(_ dict: [String: Any]) -> BrowseItem? {
        guard let title = extractRunsText(dict["title"]), !title.isEmpty else { return nil }
        let subtitle = extractRunsText(dict["subtitle"]) ?? ""
        let thumbnail = extractBestThumbnail(dict["thumbnailRenderer"]) ?? extractBestThumbnail(dict["thumbnail"])
        let aspectRatio = (dict["aspectRatio"] as? String) ?? ""
        let isWide = aspectRatio.contains("RECTANGLE_16_9")

        if let nav = dict["navigationEndpoint"] as? [String: Any] {
            if let watch = nav["watchEndpoint"] as? [String: Any],
               let videoId = watch["videoId"] as? String, !videoId.isEmpty {
                let artist = cleanArtistFromSubtitle(subtitle)
                let track = Track(
                    id: videoId,
                    title: title,
                    artist: artist,
                    album: nil,
                    durationSeconds: nil,
                    thumbnailURL: thumbnail
                )
                return BrowseItem(
                    id: "vid_\(videoId)",
                    title: title,
                    subtitle: subtitle.isEmpty ? artist : subtitle,
                    thumbnailURL: thumbnail,
                    kind: isWide ? .video(track) : .song(track),
                    isWide: isWide
                )
            }

            if let browse = nav["browseEndpoint"] as? [String: Any],
               let browseId = browse["browseId"] as? String, !browseId.isEmpty {
                let kind = classifyBrowseEndpoint(browseId: browseId, browseEndpoint: browse)
                return BrowseItem(
                    id: "card_\(browseId)",
                    title: title,
                    subtitle: subtitle,
                    thumbnailURL: thumbnail,
                    kind: kind,
                    isWide: isWide
                )
            }
        }

        if let videoId = findVideoId(in: dict), !videoId.isEmpty {
            let artist = cleanArtistFromSubtitle(subtitle)
            let track = Track(
                id: videoId,
                title: title,
                artist: artist,
                album: nil,
                durationSeconds: nil,
                thumbnailURL: thumbnail
            )
            return BrowseItem(
                id: "vid_\(videoId)",
                title: title,
                subtitle: subtitle.isEmpty ? artist : subtitle,
                thumbnailURL: thumbnail,
                kind: isWide ? .video(track) : .song(track),
                isWide: isWide
            )
        }

        return nil
    }

    private func classifyBrowseEndpoint(browseId: String, browseEndpoint: [String: Any]) -> BrowseItemKind {
        let pageType = ((browseEndpoint["browseEndpointContextSupportedConfigs"] as? [String: Any])?["browseEndpointContextMusicConfig"] as? [String: Any])?["pageType"] as? String ?? ""
        if pageType == "MUSIC_PAGE_TYPE_ARTIST" || browseId.hasPrefix("UC") {
            return .artist(browseId: browseId)
        }
        if pageType == "MUSIC_PAGE_TYPE_ALBUM" || browseId.hasPrefix("MPREb") || browseId.hasPrefix("OLAK") {
            return .album(browseId: browseId)
        }
        return .playlist(browseId: browseId)
    }

    // MARK: - Search Results Parser

    private func extractSearchResults(from root: [String: Any], filter: SearchFilter) -> [SearchResultItem] {
        var results: [SearchResultItem] = []
        var seen = Set<String>()
        collectSearchResults(from: root, filter: filter, seen: &seen, into: &results)
        return results
    }

    private func collectSearchResults(
        from node: Any,
        filter: SearchFilter,
        seen: inout Set<String>,
        into results: inout [SearchResultItem]
    ) {
        if let dict = node as? [String: Any] {
            // Top Result Hero Card (musicCardShelfRenderer)
            if let card = dict["musicCardShelfRenderer"] as? [String: Any] {
                if let topItem = parseCardShelfTopResult(card), seen.insert(topItem.id).inserted {
                    results.append(topItem)
                }
                if let subContents = card["contents"] as? [[String: Any]] {
                    for sub in subContents {
                        collectSearchResults(from: sub, filter: filter, seen: &seen, into: &results)
                    }
                }
                return
            }

            if let responsive = dict["musicResponsiveListItemRenderer"] as? [String: Any],
               let browseItem = parseResponsiveBrowseItem(responsive) {
                let resultItem = makeSearchResultItem(from: browseItem, filter: filter)
                if seen.insert(resultItem.id).inserted {
                    results.append(resultItem)
                }
                return
            }

            for (_, value) in dict {
                collectSearchResults(from: value, filter: filter, seen: &seen, into: &results)
            }
        } else if let array = node as? [Any] {
            for item in array {
                collectSearchResults(from: item, filter: filter, seen: &seen, into: &results)
            }
        }
    }

    private func parseCardShelfTopResult(_ card: [String: Any]) -> SearchResultItem? {
        guard let title = extractRunsText(card["title"]), !title.isEmpty else { return nil }
        let subtitle = extractRunsText(card["subtitle"]) ?? ""
        let thumbnail = extractBestThumbnail(card["thumbnail"])

        if let titleRuns = (card["title"] as? [String: Any])?["runs"] as? [[String: Any]],
           let firstNav = titleRuns.first?["navigationEndpoint"] as? [String: Any] {
            if let watch = firstNav["watchEndpoint"] as? [String: Any],
               let videoId = watch["videoId"] as? String {
                let artist = cleanArtistFromSubtitle(subtitle)
                let track = Track(id: videoId, title: title, artist: artist, thumbnailURL: thumbnail)
                return SearchResultItem(
                    id: "top_song_\(videoId)",
                    title: title,
                    subtitle: subtitle,
                    typeLabel: "Song",
                    thumbnailURL: thumbnail,
                    kind: .song(track)
                )
            }
            if let browse = firstNav["browseEndpoint"] as? [String: Any],
               let browseId = browse["browseId"] as? String {
                let kind = classifyBrowseEndpoint(browseId: browseId, browseEndpoint: browse)
                let label: String = {
                    switch kind {
                    case .artist: return "Artist"
                    case .album: return "Album"
                    case .playlist: return "Playlist"
                    default: return "Top Result"
                    }
                }()
                return SearchResultItem(
                    id: "top_\(browseId)",
                    title: title,
                    subtitle: subtitle,
                    typeLabel: label,
                    thumbnailURL: thumbnail,
                    kind: kind
                )
            }
        }
        return nil
    }

    private func makeSearchResultItem(from item: BrowseItem, filter: SearchFilter) -> SearchResultItem {
        let typeLabel: String = {
            switch item.kind {
            case .song: return "Song"
            case .video: return "Video"
            case .album: return "Album"
            case .artist: return "Artist"
            case .playlist: return "Playlist"
            }
        }()
        return SearchResultItem(
            id: item.id,
            title: item.title,
            subtitle: item.subtitle,
            typeLabel: typeLabel,
            thumbnailURL: item.thumbnailURL,
            kind: item.kind
        )
    }

    // MARK: - Album & Artist Header Extractors

    private struct AlbumHeaderInfo {
        var title: String = ""
        var subtitle: String = ""
        var artistName: String = ""
        var artistId: String?
        var year: String?
        var trackCountText: String?
        var thumbnailURL: String?
        var description: String?
    }

    private func extractAlbumHeader(from node: Any) -> AlbumHeaderInfo {
        var info = AlbumHeaderInfo()
        findAlbumHeader(in: node, info: &info)
        return info
    }

    private func findAlbumHeader(in node: Any, info: inout AlbumHeaderInfo) {
        if let dict = node as? [String: Any] {
            if let header = (dict["musicResponsiveHeaderRenderer"] as? [String: Any])
                ?? (dict["musicDetailHeaderRenderer"] as? [String: Any]) {
                info.title = extractRunsText(header["title"]) ?? ""
                info.subtitle = extractRunsText(header["subtitle"]) ?? ""
                info.thumbnailURL = extractBestThumbnail(header["thumbnail"])
                info.description = extractRunsText((header["description"] as? [String: Any])?["musicDescriptionShelfRenderer"].flatMap { ($0 as? [String: Any])?["description"] })
                    ?? extractRunsText(header["description"])
                info.trackCountText = extractRunsText(header["secondSubtitle"])

                let straplineRuns = ((header["straplineTextOne"] as? [String: Any])?["runs"] as? [[String: Any]]) ?? []
                let subtitleRuns = ((header["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]]) ?? []
                for run in straplineRuns + subtitleRuns {
                    let text = (run["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    if let browse = (run["navigationEndpoint"] as? [String: Any])?["browseEndpoint"] as? [String: Any],
                       let bid = browse["browseId"] as? String, bid.hasPrefix("UC") {
                        if info.artistName.isEmpty { info.artistName = text }
                        if info.artistId == nil { info.artistId = bid }
                    }
                    if info.year == nil, text.count == 4, Int(text) != nil {
                        info.year = text
                    }
                }
                if info.artistName.isEmpty {
                    let strap = extractRunsText(header["straplineTextOne"]) ?? ""
                    info.artistName = strap.isEmpty ? cleanArtistFromSubtitle(info.subtitle) : strap
                }
                return
            }
            for (_, value) in dict {
                findAlbumHeader(in: value, info: &info)
                if !info.title.isEmpty { return }
            }
        } else if let array = node as? [Any] {
            for item in array {
                findAlbumHeader(in: item, info: &info)
                if !info.title.isEmpty { return }
            }
        }
    }

    private struct ArtistHeaderInfo {
        var name: String = ""
        var subscribers: String?
        var description: String?
        var thumbnailURL: String?
    }

    private func extractArtistHeader(from node: Any) -> ArtistHeaderInfo {
        var info = ArtistHeaderInfo()
        findArtistHeader(in: node, info: &info)
        return info
    }

    private func findArtistHeader(in node: Any, info: inout ArtistHeaderInfo) {
        if let dict = node as? [String: Any] {
            if let header = (dict["musicImmersiveHeaderRenderer"] as? [String: Any])
                ?? (dict["musicVisualHeaderRenderer"] as? [String: Any]) {
                info.name = extractRunsText(header["title"]) ?? ""
                info.description = extractRunsText(header["description"])
                info.thumbnailURL = extractBestThumbnail(header["thumbnail"])
                    ?? extractBestThumbnail(header["foregroundThumbnail"])
                if let subBtn = (header["subscriptionButton"] as? [String: Any])?["subscribeButtonRenderer"] as? [String: Any] {
                    info.subscribers = extractRunsText(subBtn["longSubscriberCountText"])
                        ?? extractRunsText(subBtn["shortSubscriberCountText"])
                }
                return
            }
            for (_, value) in dict {
                findArtistHeader(in: value, info: &info)
                if !info.name.isEmpty { return }
            }
        } else if let array = node as? [Any] {
            for item in array {
                findArtistHeader(in: item, info: &info)
                if !info.name.isEmpty { return }
            }
        }
    }

    private func collectTracksFromNode(
        _ node: Any,
        fallbackArtist: String,
        fallbackAlbum: String?,
        fallbackAlbumId: String?,
        fallbackThumbnail: String?,
        seen: inout Set<String>,
        into tracks: inout [Track]
    ) {
        if let dict = node as? [String: Any] {
            if let responsive = dict["musicResponsiveListItemRenderer"] as? [String: Any],
               let item = parseResponsiveBrowseItem(responsive),
               let t = item.track,
               seen.insert(t.id).inserted {
                let merged = Track(
                    id: t.id,
                    title: t.title,
                    artist: t.artist == "Unknown Artist" && !fallbackArtist.isEmpty ? fallbackArtist : t.artist,
                    album: t.album ?? fallbackAlbum,
                    durationSeconds: t.durationSeconds,
                    thumbnailURL: t.thumbnailURL ?? fallbackThumbnail,
                    albumId: t.albumId ?? fallbackAlbumId,
                    artistId: t.artistId,
                    rank: t.rank
                )
                tracks.append(merged)
                return
            }
            for (_, value) in dict {
                collectTracksFromNode(
                    value,
                    fallbackArtist: fallbackArtist,
                    fallbackAlbum: fallbackAlbum,
                    fallbackAlbumId: fallbackAlbumId,
                    fallbackThumbnail: fallbackThumbnail,
                    seen: &seen,
                    into: &tracks
                )
            }
        } else if let array = node as? [Any] {
            for item in array {
                collectTracksFromNode(
                    item,
                    fallbackArtist: fallbackArtist,
                    fallbackAlbum: fallbackAlbum,
                    fallbackAlbumId: fallbackAlbumId,
                    fallbackThumbnail: fallbackThumbnail,
                    seen: &seen,
                    into: &tracks
                )
            }
        }
    }

    // MARK: - Playlist Panel Queue Parser

    private func collectPlaylistPanelTracks(from node: Any, seen: inout Set<String>, into tracks: inout [Track]) {
        if let dict = node as? [String: Any] {
            if let panel = dict["playlistPanelVideoRenderer"] as? [String: Any],
               let videoId = panel["videoId"] as? String,
               !videoId.isEmpty,
               !seen.contains(videoId) {
                let title = extractRunsText(panel["title"]) ?? "Unknown Title"
                let artist = extractRunsText(panel["shortBylineText"])
                    ?? extractRunsText(panel["longBylineText"])
                    ?? "Unknown Artist"
                let durationText = extractRunsText(panel["lengthText"])
                let duration = durationText.flatMap(parseDuration)
                let thumb = extractBestThumbnail(panel["thumbnail"])
                seen.insert(videoId)
                tracks.append(Track(
                    id: videoId,
                    title: title,
                    artist: cleanArtistFromSubtitle(artist),
                    album: nil,
                    durationSeconds: duration,
                    thumbnailURL: thumb
                ))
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

    // MARK: - Low-Level JSON Helpers

    private func extractArtistAlbumDuration(
        col1Runs: [[String: Any]],
        col2Runs: [[String: Any]],
        fixedCols: Any?
    ) -> (artist: String, artistId: String?, album: String?, albumId: String?, duration: Int?) {
        var artistNames: [String] = []
        var artistId: String?
        var albumName: String?
        var albumId: String?
        var duration: Int?

        let ignoreLabels: Set<String> = ["song", "video", "single", "album", "ep", "podcast", "episode"]

        for run in col1Runs {
            let text = (run["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, text != "•", text != "·", text != "&", text != "," else { continue }
            if let dur = parseDuration(text) {
                duration = dur
                continue
            }
            if let browse = (run["navigationEndpoint"] as? [String: Any])?["browseEndpoint"] as? [String: Any],
               let bid = browse["browseId"] as? String {
                if bid.hasPrefix("UC") {
                    artistNames.append(text)
                    if artistId == nil { artistId = bid }
                    continue
                } else if bid.hasPrefix("MPREb") || bid.hasPrefix("OLAK") {
                    albumName = text
                    albumId = bid
                    continue
                }
            }
            let lower = text.lowercased()
            if ignoreLabels.contains(lower) || lower.contains("play") || lower.contains("view") || lower.contains("lượt") {
                continue
            }
            if artistNames.isEmpty {
                artistNames.append(text)
            }
        }

        for run in col2Runs {
            let text = (run["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, text != "•", text != "·" else { continue }
            if let browse = (run["navigationEndpoint"] as? [String: Any])?["browseEndpoint"] as? [String: Any],
               let bid = browse["browseId"] as? String,
               (bid.hasPrefix("MPREb") || bid.hasPrefix("OLAK")) {
                albumName = text
                albumId = bid
            } else if albumName == nil, !text.lowercased().contains("play"), !text.lowercased().contains("view") {
                albumName = text
            }
        }

        if duration == nil, let fixed = fixedCols as? [[String: Any]] {
            for col in fixed {
                if let renderer = col["musicResponsiveListItemFixedColumnRenderer"] as? [String: Any],
                   let text = extractRunsText(renderer["text"]),
                   let dur = parseDuration(text) {
                    duration = dur
                    break
                }
            }
        }

        let artist = artistNames.isEmpty ? "Unknown Artist" : artistNames.joined(separator: ", ")
        return (artist, artistId, albumName, albumId, duration)
    }

    private func extractFlexColumnRuns(_ col: [String: Any]) -> [[String: Any]] {
        guard let renderer = col["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
              let text = renderer["text"] as? [String: Any],
              let runs = text["runs"] as? [[String: Any]] else { return [] }
        return runs
    }

    private func cleanArtistFromSubtitle(_ subtitle: String) -> String {
        let parts = subtitle
            .components(separatedBy: "•")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let filtered = parts.filter { part in
            let lower = part.lowercased()
            if ["song", "video", "album", "ep", "single", "playlist", "artist"].contains(lower) { return false }
            if lower.contains("view") || lower.contains("play") || lower.contains("subscriber") { return false }
            if parseDuration(part) != nil { return false }
            if part.count == 4, Int(part) != nil { return false }
            return true
        }
        return filtered.first ?? parts.first ?? "Unknown Artist"
    }

    private func extractRunsText(_ obj: Any?) -> String? {
        guard let dict = obj as? [String: Any] else { return nil }
        if let simple = dict["simpleText"] as? String {
            return simple
        }
        if let runs = dict["runs"] as? [[String: Any]] {
            let joined = runs.compactMap { $0["text"] as? String }.joined()
            return joined.isEmpty ? nil : joined
        }
        return nil
    }

    private func extractBestThumbnail(_ obj: Any?) -> String? {
        guard let obj else { return nil }
        var bestURL: String?
        var bestArea = -1
        findBestThumbnail(in: obj, bestURL: &bestURL, bestArea: &bestArea)
        return bestURL
    }

    private func findBestThumbnail(in node: Any, bestURL: inout String?, bestArea: inout Int) {
        if let dict = node as? [String: Any] {
            if let thumbs = dict["thumbnails"] as? [[String: Any]] {
                for thumb in thumbs {
                    guard let url = thumb["url"] as? String, !url.isEmpty else { continue }
                    let w = thumb["width"] as? Int ?? 0
                    let h = thumb["height"] as? Int ?? 0
                    let area = w * h
                    if area >= bestArea {
                        bestArea = area
                        bestURL = url
                    }
                }
            }
            for (_, value) in dict {
                findBestThumbnail(in: value, bestURL: &bestURL, bestArea: &bestArea)
            }
        } else if let array = node as? [Any] {
            for item in array {
                findBestThumbnail(in: item, bestURL: &bestURL, bestArea: &bestArea)
            }
        }
    }

    private func findVideoId(in node: Any) -> String? {
        if let dict = node as? [String: Any] {
            if let watch = dict["watchEndpoint"] as? [String: Any],
               let videoId = watch["videoId"] as? String,
               !videoId.isEmpty {
                return videoId
            }
            if let videoId = dict["videoId"] as? String, !videoId.isEmpty {
                return videoId
            }
            for (_, value) in dict {
                if let found = findVideoId(in: value) { return found }
            }
        } else if let array = node as? [Any] {
            for item in array {
                if let found = findVideoId(in: item) { return found }
            }
        }
        return nil
    }

    private func parseDuration(_ text: String) -> Int? {
        let parts = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":")
        guard parts.count == 2 || parts.count == 3 else { return nil }
        let nums = parts.compactMap { Int($0) }
        guard nums.count == parts.count else { return nil }
        if nums.count == 2 {
            return nums[0] * 60 + nums[1]
        }
        return nums[0] * 3600 + nums[1] * 60 + nums[2]
    }
}
