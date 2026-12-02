import AVFoundation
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
    case verticalGrid
    case verticalList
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

    var isHLS: Bool {
        mimeType.lowercased().contains("mpegurl") || url.pathExtension.lowercased() == "m3u8"
    }

    /// Clean codec & bitrate badge label for NowPlayingSheet (e.g. "AAC • 131 kbps", "OPUS • 160 kbps", "HLS • AAC").
    var qualityBadgeLabel: String {
        let lower = mimeType.lowercased()
        let kbps = max(1, Int((Double(bitrate) / 1000.0).rounded()))
        if lower.contains("mpegurl") {
            return "HLS • AAC"
        }
        if lower.contains("flac") || lower.contains("alac") {
            return "LOSSLESS • 48 kHz"
        }
        if lower.contains("opus") {
            return "OPUS • \(kbps) kbps"
        }
        if lower.contains("mp4a") || lower.contains("audio/mp4") || lower.contains("aac") {
            return "AAC • \(kbps) kbps"
        }
        return "AUDIO • \(kbps) kbps"
    }

    /// Minimalist short codec tag for NowPlayingSheet (e.g. "AAC", "OPUS", "LOSSLESS", "HLS").
    var shortCodecLabel: String {
        let lower = mimeType.lowercased()
        if lower.contains("mpegurl") { return "HLS" }
        if lower.contains("flac") || lower.contains("alac") { return "LOSSLESS" }
        if lower.contains("opus") { return "OPUS" }
        if lower.contains("mp4a") || lower.contains("audio/mp4") || lower.contains("aac") { return "AAC" }
        if lower.contains("mp3") || lower.contains("mpeg") { return "MP3" }
        return "AUDIO"
    }
}

enum AudioQualityInspector {
    /// Inspects a local downloaded audio file's AudioStreamBasicDescription to extract exact codec & sample rate.
    static func inspect(localURL: URL) async -> (full: String, short: String) {
        let asset = AVURLAsset(url: localURL)
        guard let tracks = try? await asset.loadTracks(withMediaType: .audio),
              let audioTrack = tracks.first else {
            return ("AAC • LOCAL", "AAC")
        }
        let estimatedBitrate = (try? await audioTrack.load(.estimatedDataRate)) ?? 0
        let kbps = estimatedBitrate > 0 ? Int((estimatedBitrate / 1000.0).rounded()) : 0

        if let descriptions = try? await audioTrack.load(.formatDescriptions),
           let desc = descriptions.first,
           let asbdPtr = CMAudioFormatDescriptionGetStreamBasicDescription(desc) {
            let asbd = asbdPtr.pointee
            let sampleKHz = asbd.mSampleRate > 0 ? String(format: "%.1f kHz", asbd.mSampleRate / 1000.0) : "44.1 kHz"
            switch asbd.mFormatID {
            case kAudioFormatFLAC, kAudioFormatAppleLossless, kAudioFormatLinearPCM:
                return ("LOSSLESS • \(sampleKHz)", "LOSSLESS")
            case kAudioFormatOpus:
                return (kbps > 0 ? "OPUS • \(kbps) kbps" : "OPUS • \(sampleKHz)", "OPUS")
            case kAudioFormatMPEG4AAC, kAudioFormatMPEG4AAC_HE, kAudioFormatMPEG4AAC_HE_V2:
                return (kbps > 0 ? "AAC • \(kbps) kbps" : "AAC • \(sampleKHz)", "AAC")
            case kAudioFormatMPEGLayer3:
                return (kbps > 0 ? "MP3 • \(kbps) kbps" : "MP3 • \(sampleKHz)", "MP3")
            default:
                return (kbps > 0 ? "AAC • \(kbps) kbps" : "AUDIO • \(sampleKHz)", "AAC")
            }
        }
        return (kbps > 0 ? "AAC • \(kbps) kbps" : "AAC • LOCAL", "AAC")
    }

    static func qualityLabel(for localURL: URL) async -> String {
        await inspect(localURL: localURL).full
    }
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

// MARK: - Offline Download & GrabShorts API Models

struct DownloadedTrack: Identifiable, Codable, Hashable {
    let id: String
    let track: Track
    let audioFileName: String
    let artworkFileName: String?
    let fileExtension: String
    let fileSizeBytes: Int64
    let sourceKind: String
    let downloadedAt: Date

    var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }
}

enum DownloadState: Equatable {
    case idle
    case queued
    case resolving
    case downloading(progress: Double, receivedBytes: Int64, totalBytes: Int64?)
    case failed(String)

    var isActive: Bool {
        switch self {
        case .queued, .resolving, .downloading:
            return true
        case .idle, .failed:
            return false
        }
    }

    var progressFraction: Double? {
        switch self {
        case .downloading(let progress, _, let totalBytes):
            guard let totalBytes, totalBytes > 0 else { return nil }
            return progress
        default:
            return nil
        }
    }
}

struct GrabShortsRequest: Encodable, Sendable {
    let url: String
    let platform: String
    let dt: String
}

struct GrabShortsMediaItem: Decodable, Sendable {
    let url: String?
    let `extension`: String?
    let quality: String?
    let label: String?
    let contentLength: Int64?
    let height: Int?

    enum CodingKeys: String, CodingKey {
        case url
        case `extension`
        case quality
        case label
        case contentLength
        case height
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        url = try container.decodeIfPresent(String.self, forKey: .url)
        `extension` = try container.decodeIfPresent(String.self, forKey: .extension)
        quality = try container.decodeIfPresent(String.self, forKey: .quality)
        label = try container.decodeIfPresent(String.self, forKey: .label)
        height = try container.decodeIfPresent(Int.self, forKey: .height)
        if let intVal = try? container.decodeIfPresent(Int64.self, forKey: .contentLength) {
            contentLength = intVal
        } else if let strVal = try? container.decodeIfPresent(String.self, forKey: .contentLength) {
            contentLength = Int64(strVal)
        } else if let doubleVal = try? container.decodeIfPresent(Double.self, forKey: .contentLength) {
            contentLength = Int64(doubleVal)
        } else {
            contentLength = nil
        }
    }
}

struct GrabShortsData: Decodable, Sendable {
    let title: String?
    let author: String?
    let duration: Double?
    let thumbnail: String?
    let source: String?
    let originUrl: String?
    let normals: [GrabShortsMediaItem]?
    let audios: [GrabShortsMediaItem]?
    let videos: [GrabShortsMediaItem]?

    enum CodingKeys: String, CodingKey {
        case title, author, duration, thumbnail, source, originUrl, normals, audios, videos
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        author = try container.decodeIfPresent(String.self, forKey: .author)
        thumbnail = try container.decodeIfPresent(String.self, forKey: .thumbnail)
        source = try container.decodeIfPresent(String.self, forKey: .source)
        originUrl = try container.decodeIfPresent(String.self, forKey: .originUrl)
        normals = try container.decodeIfPresent([GrabShortsMediaItem].self, forKey: .normals)
        audios = try container.decodeIfPresent([GrabShortsMediaItem].self, forKey: .audios)
        videos = try container.decodeIfPresent([GrabShortsMediaItem].self, forKey: .videos)
        if let doubleDur = try? container.decodeIfPresent(Double.self, forKey: .duration) {
            duration = doubleDur
        } else if let strDur = try? container.decodeIfPresent(String.self, forKey: .duration) {
            duration = Self.parseDurationString(strDur)
        } else {
            duration = nil
        }
    }

    private static func parseDurationString(_ raw: String) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let numeric = Double(trimmed) {
            return numeric
        }
        let parts = trimmed.split(separator: ":").compactMap { Double($0) }
        guard !parts.isEmpty else { return nil }
        return parts.reduce(0) { ($0 * 60) + $1 }
    }
}

struct GrabShortsResponse: Decodable, Sendable {
    let code: String?
    let codeMsg: String?
    let data: GrabShortsData?
    let downloadHeaders: [String: String]?
}

struct ResolvedDownloadStream: Sendable {
    let url: URL
    let fileExtension: String
    let expectedSizeBytes: Int64
    let sourceKind: String
    let customHeaders: [String: String]
    let title: String?
    let author: String?
    let thumbnailURL: String?
    let durationSeconds: Int?
}
