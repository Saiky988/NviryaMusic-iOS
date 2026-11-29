import Foundation
import SwiftUI
import UIKit

enum Brand {
    // #1D4ED8
    static let accent = Color(red: 29.0 / 255.0, green: 78.0 / 255.0, blue: 216.0 / 255.0)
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
    var customCoverFilename: String?
    let createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        tracks: [Track] = [],
        customCoverFilename: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.tracks = tracks
        self.customCoverFilename = customCoverFilename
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

    /// Derives a lush, high-contrast Apple Music editorial gradient from the InnerTube category color
    /// so pastel hues never wash out bold white typography.
    var richGradientColors: [Color] {
        let baseUI: UIColor
        if let argb = accentColorValue {
            let r = CGFloat((argb >> 16) & 0xFF) / 255.0
            let g = CGFloat((argb >> 8) & 0xFF) / 255.0
            let b = CGFloat(argb & 0xFF) / 255.0
            baseUI = UIColor(red: r, green: g, blue: b, alpha: 1.0)
        } else {
            let hash = abs(title.hashValue)
            let hue = CGFloat(hash % 360) / 360.0
            baseUI = UIColor(hue: hue, saturation: 0.72, brightness: 0.62, alpha: 1.0)
        }

        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        baseUI.getHue(&h, saturation: &s, brightness: &b, alpha: &a)

        let topSat = min(max(s, 0.56), 0.84)
        let topBri = min(max(b, 0.46), 0.68)
        let bottomHue = (h + 0.04).truncatingRemainder(dividingBy: 1.0)
        let bottomSat = min(topSat + 0.10, 0.92)
        let bottomBri = max(topBri - 0.16, 0.28)

        return [
            Color(hue: Double(h), saturation: Double(topSat), brightness: Double(topBri)),
            Color(hue: Double(bottomHue), saturation: Double(bottomSat), brightness: Double(bottomBri))
        ]
    }

    /// Maps genre/mood keywords to an Apple Music-style monochrome SF Symbol watermark.
    var watermarkSymbol: String {
        let lower = title.lowercased()
        if lower.contains("chill") || lower.contains("relax") || lower.contains("ambient") { return "wind" }
        if lower.contains("workout") || lower.contains("fitness") || lower.contains("gym") { return "figure.run" }
        if lower.contains("focus") || lower.contains("study") { return "brain.head.profile" }
        if lower.contains("romance") || lower.contains("love") || lower.contains("r&b") || lower.contains("soul") { return "heart.fill" }
        if lower.contains("party") || lower.contains("dance") || lower.contains("club") { return "sparkles" }
        if lower.contains("commute") || lower.contains("drive") || lower.contains("travel") { return "car.fill" }
        if lower.contains("feel good") || lower.contains("happy") || lower.contains("summer") { return "sun.max.fill" }
        if lower.contains("energize") || lower.contains("energy") || lower.contains("electronic") || lower.contains("edm") { return "bolt.fill" }
        if lower.contains("sleep") || lower.contains("night") || lower.contains("lullaby") { return "moon.stars.fill" }
        if lower.contains("sad") || lower.contains("heartbreak") || lower.contains("melanchol") { return "cloud.rain.fill" }
        if lower.contains("hip-hop") || lower.contains("hip hop") || lower.contains("rap") { return "mic.fill" }
        if lower.contains("rock") || lower.contains("metal") || lower.contains("punk") { return "guitars.fill" }
        if lower.contains("classical") || lower.contains("piano") || lower.contains("soundtrack") { return "pianokeys" }
        if lower.contains("jazz") || lower.contains("blues") { return "music.quarternote.3" }
        if lower.contains("indie") || lower.contains("alternative") || lower.contains("lo-fi") { return "headphones" }
        if lower.contains("country") || lower.contains("folk") || lower.contains("acoustic") { return "leaf.fill" }
        if lower.contains("v-pop") || lower.contains("k-pop") || lower.contains("j-pop") || lower.contains("c-pop") || lower.contains("pop") { return "star.fill" }
        if lower.contains("african") || lower.contains("arabic") || lower.contains("latin") || lower.contains("bollywood") || lower.contains("indian") || lower.contains("mandopop") || lower.contains("cantopop") { return "globe.americas.fill" }
        return "music.note"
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
