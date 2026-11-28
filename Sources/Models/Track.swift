import Foundation
import SwiftUI

enum Brand {
    static let accent = Color(red: 0.98, green: 0.18, blue: 0.28)
}

enum ArtworkDisplayStyle: String, CaseIterable, Identifiable {
    case fullBleed
    case floatingCard

    var id: String { rawValue }

    var label: String {
        switch self {
        case .fullBleed: return "Full-Bleed Artwork"
        case .floatingCard: return "Floating Card"
        }
    }
}

enum LyricsHighlightMode: String, CaseIterable, Identifiable {
    case auto
    case wordByWord
    case lineByLine

    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto: return "Auto"
        case .wordByWord: return "Word-by-Word"
        case .lineByLine: return "Line-by-Line"
        }
    }
}

enum ArtworkURLHelper {
    static func highResCandidates(from raw: String?, videoId: String? = nil) -> [URL] {
        var urls: [URL] = []

        func appendUnique(_ string: String?) {
            guard let string, !string.isEmpty, let url = URL(string: string) else { return }
            if !urls.contains(url) {
                urls.append(url)
            }
        }

        if let raw, !raw.isEmpty {
            if raw.contains("lh3.googleusercontent.com") || raw.contains("yt3.ggpht.com") {
                if raw.range(of: #"=w\d+-h\d+[^&]*"#, options: .regularExpression) != nil {
                    let hd = raw.replacingOccurrences(
                        of: #"=w\d+-h\d+[^&]*"#,
                        with: "=w1080-h1080-l95-rj",
                        options: .regularExpression
                    )
                    appendUnique(hd)
                } else if raw.range(of: #"=s\d+[^&]*"#, options: .regularExpression) != nil {
                    let hd = raw.replacingOccurrences(
                        of: #"=s\d+[^&]*"#,
                        with: "=s1080",
                        options: .regularExpression
                    )
                    appendUnique(hd)
                } else {
                    appendUnique(raw + "=w1080-h1080-l95-rj")
                }
            }
        }

        if let videoId, !videoId.isEmpty {
            appendUnique("https://i.ytimg.com/vi/\(videoId)/maxresdefault.jpg")
            appendUnique("https://i.ytimg.com/vi/\(videoId)/hq720.jpg")
            appendUnique("https://i.ytimg.com/vi/\(videoId)/sddefault.jpg")
            appendUnique("https://i.ytimg.com/vi/\(videoId)/hqdefault.jpg")
        }

        appendUnique(raw)
        return urls
    }
}

struct Track: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let album: String?
    let durationSeconds: Int?
    let thumbnailURL: String?
    let albumId: String?
    let artistId: String?
    let rank: Int?

    init(
        id: String,
        title: String,
        artist: String,
        album: String? = nil,
        durationSeconds: Int? = nil,
        thumbnailURL: String? = nil,
        albumId: String? = nil,
        artistId: String? = nil,
        rank: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.durationSeconds = durationSeconds
        self.thumbnailURL = thumbnailURL
        self.albumId = albumId
        self.artistId = artistId
        self.rank = rank
    }

    var highResArtworkCandidates: [URL] {
        ArtworkURLHelper.highResCandidates(from: thumbnailURL, videoId: id)
    }

    var highResArtworkURL: URL? {
        highResArtworkCandidates.first
    }

    var formattedDuration: String {
        guard let durationSeconds, durationSeconds > 0 else { return "" }
        return Self.formatTime(Double(durationSeconds))
    }

    static func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

struct Playlist: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var tracks: [Track]
    let createdAt: Date

    init(id: UUID = UUID(), name: String, tracks: [Track] = [], createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.tracks = tracks
        self.createdAt = createdAt
    }
}

struct SavedAlbum: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let thumbnailURL: String?
    let year: String?
    let isPlaylist: Bool
    let savedAt: Date

    init(
        id: String,
        title: String,
        artist: String,
        thumbnailURL: String? = nil,
        year: String? = nil,
        isPlaylist: Bool = false,
        savedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.thumbnailURL = thumbnailURL
        self.year = year
        self.isPlaylist = isPlaylist
        self.savedAt = savedAt
    }

    var artworkCandidates: [URL] {
        ArtworkURLHelper.highResCandidates(from: thumbnailURL)
    }
}

// MARK: - Home, Discover, Album, Artist & Search Models

struct HomeSection: Identifiable, Hashable {
    let id: String
    let title: String
    let tracks: [Track]
}

struct MoodChip: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let browseId: String
    let params: String?
    let isSelected: Bool
}

struct MoodCategory: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let browseId: String
    let params: String?
    let accentColorValue: UInt32?

    var accentColor: Color {
        guard let argb = accentColorValue else { return Brand.accent }
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }
}

enum BrowseItemKind: Hashable, Sendable {
    case song(Track)
    case album(browseId: String)
    case playlist(browseId: String)
    case artist(browseId: String)
    case video(Track)
}

struct BrowseItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let thumbnailURL: String?
    let kind: BrowseItemKind
    let isWide: Bool
    let rank: Int?
    let badge: String?

    init(
        id: String,
        title: String,
        subtitle: String,
        thumbnailURL: String? = nil,
        kind: BrowseItemKind,
        isWide: Bool = false,
        rank: Int? = nil,
        badge: String? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.thumbnailURL = thumbnailURL
        self.kind = kind
        self.isWide = isWide
        self.rank = rank
        self.badge = badge
    }

    var track: Track? {
        switch kind {
        case .song(let t), .video(let t): return t
        default: return nil
        }
    }

    var isArtist: Bool {
        if case .artist = kind { return true }
        return false
    }

    var artworkCandidates: [URL] {
        switch kind {
        case .song(let t), .video(let t):
            return ArtworkURLHelper.highResCandidates(from: thumbnailURL ?? t.thumbnailURL, videoId: t.id)
        default:
            return ArtworkURLHelper.highResCandidates(from: thumbnailURL)
        }
    }
}

enum BrowseSectionLayout: Hashable, Sendable {
    case carousel
    case fourRowSongs
    case rankedSongs
    case wideVideos
    case moodCategories
    case featuredHero
}

struct BrowseSection: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let strapline: String?
    let layout: BrowseSectionLayout
    let items: [BrowseItem]
    let moodCategories: [MoodCategory]
    let moreBrowseId: String?
    let moreParams: String?

    init(
        id: String,
        title: String,
        strapline: String? = nil,
        layout: BrowseSectionLayout,
        items: [BrowseItem] = [],
        moodCategories: [MoodCategory] = [],
        moreBrowseId: String? = nil,
        moreParams: String? = nil
    ) {
        self.id = id
        self.title = title
        self.strapline = strapline
        self.layout = layout
        self.items = items
        self.moodCategories = moodCategories
        self.moreBrowseId = moreBrowseId
        self.moreParams = moreParams
    }

    var tracks: [Track] {
        items.compactMap(\.track)
    }
}

struct HomeFeedResult: Sendable {
    let chips: [MoodChip]
    let sections: [BrowseSection]
    let continuation: String?
}

struct ExploreQuickNav: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let browseId: String
    let iconName: String
}

struct ExploreFeedResult: Sendable {
    let quickNavs: [ExploreQuickNav]
    let sections: [BrowseSection]
}

struct AlbumDetail: Hashable, Sendable {
    let browseId: String
    let title: String
    let subtitle: String
    let artistName: String
    let artistId: String?
    let year: String?
    let trackCountText: String?
    let thumbnailURL: String?
    let description: String?
    let isPlaylist: Bool
    let tracks: [Track]

    var artworkCandidates: [URL] {
        ArtworkURLHelper.highResCandidates(from: thumbnailURL ?? tracks.first?.thumbnailURL)
    }
}

struct ArtistDetail: Hashable, Sendable {
    let browseId: String
    let name: String
    let subscribers: String?
    let description: String?
    let thumbnailURL: String?
    let topSongs: [Track]
    let sections: [BrowseSection]

    var artworkCandidates: [URL] {
        ArtworkURLHelper.highResCandidates(from: thumbnailURL ?? topSongs.first?.thumbnailURL)
    }
}

enum SearchScope: String, CaseIterable, Identifiable {
    case catalog
    case library

    var id: String { rawValue }

    var label: String {
        switch self {
        case .catalog: return "Nvirya Music"
        case .library: return "Library"
        }
    }
}

enum SearchFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case songs
    case albums
    case artists
    case playlists

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "Top Results"
        case .songs: return "Songs"
        case .albums: return "Albums"
        case .artists: return "Artists"
        case .playlists: return "Playlists"
        }
    }

    var innerTubeParams: String? {
        switch self {
        case .all: return nil
        case .songs: return "EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D"
        case .albums: return "EgWKAQIYAWoKEAkQBRAKEAMQBA%3D%3D"
        case .artists: return "EgWKAQIgAWoKEAkQBRAKEAMQBA%3D%3D"
        case .playlists: return "EgWKAQIoAWoKEAkQBRAKEAMQBA%3D%3D"
        }
    }
}

struct SearchResultItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let typeLabel: String
    let thumbnailURL: String?
    let kind: BrowseItemKind

    var track: Track? {
        switch kind {
        case .song(let t), .video(let t): return t
        default: return nil
        }
    }

    var artworkCandidates: [URL] {
        switch kind {
        case .song(let t), .video(let t):
            return ArtworkURLHelper.highResCandidates(from: thumbnailURL ?? t.thumbnailURL, videoId: t.id)
        default:
            return ArtworkURLHelper.highResCandidates(from: thumbnailURL)
        }
    }
}

enum BrowseDestination: Hashable {
    case album(browseId: String, title: String, thumbnailURL: String?)
    case artist(browseId: String, name: String, thumbnailURL: String?)
    case category(browseId: String, params: String?, title: String)
}

// MARK: - Stream & Lyrics Models

struct StreamInfo: Sendable {
    let url: URL
    let clientName: String
    let mimeType: String
    let bitrate: Int
    let expiresAt: Date
    let durationSeconds: Int?
    let artworkURL: String?
}

struct LyricWord: Identifiable, Hashable, Sendable {
    let id: Int
    let time: TimeInterval
    let text: String
}

struct LyricLine: Identifiable, Hashable, Sendable {
    let id: Int
    let time: TimeInterval
    let text: String
    let words: [LyricWord]?

    init(id: Int, time: TimeInterval, text: String, words: [LyricWord]? = nil) {
        self.id = id
        self.time = time
        self.text = text
        self.words = words
    }
}

struct LyricsResult: Equatable, Sendable {
    let lines: [LyricLine]
    let isSynced: Bool
    let hasWordTimings: Bool
    let provider: String

    init(lines: [LyricLine], isSynced: Bool, hasWordTimings: Bool = false, provider: String) {
        self.lines = lines
        self.isSynced = isSynced
        self.hasWordTimings = hasWordTimings
        self.provider = provider
    }
}

enum RepeatMode: String, CaseIterable, Codable {
    case off
    case all
    case one

    var next: RepeatMode {
        switch self {
        case .off: return .all
        case .all: return .one
        case .one: return .off
        }
    }

    var iconName: String {
        switch self {
        case .off, .all: return "repeat"
        case .one: return "repeat.1"
        }
    }
}

enum SleepTimerOption: Equatable, Hashable, Identifiable {
    case off
    case minutes(Int)
    case endOfTrack

    var id: String {
        switch self {
        case .off: return "off"
        case .minutes(let m): return "min_\(m)"
        case .endOfTrack: return "endOfTrack"
        }
    }

    var label: String {
        switch self {
        case .off: return "Off"
        case .minutes(let m): return "\(m) min"
        case .endOfTrack: return "End of Track"
        }
    }

    static let presets: [SleepTimerOption] = [
        .off,
        .minutes(15),
        .minutes(30),
        .minutes(45),
        .minutes(60),
        .endOfTrack
    ]
}
