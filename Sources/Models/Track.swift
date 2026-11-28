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

struct Track: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let album: String?
    let durationSeconds: Int?
    let thumbnailURL: String?

    /// Ordered high-resolution artwork candidates (1080p / maxresdefault -> hq720 -> sddefault -> hqdefault -> original).
    var highResArtworkCandidates: [URL] {
        var urls: [URL] = []

        func appendUnique(_ string: String?) {
            guard let string, !string.isEmpty, let url = URL(string: string) else { return }
            if !urls.contains(url) {
                urls.append(url)
            }
        }

        if let raw = thumbnailURL, !raw.isEmpty {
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

        // Always include crisp YouTube HD video thumbnails (maxresdefault 1280x720 -> hq720 1280x720)
        if !id.isEmpty {
            appendUnique("https://i.ytimg.com/vi/\(id)/maxresdefault.jpg")
            appendUnique("https://i.ytimg.com/vi/\(id)/hq720.jpg")
            appendUnique("https://i.ytimg.com/vi/\(id)/sddefault.jpg")
            appendUnique("https://i.ytimg.com/vi/\(id)/hqdefault.jpg")
        }

        appendUnique(thumbnailURL)
        return urls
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

struct HomeSection: Identifiable, Hashable {
    let id: String
    let title: String
    let tracks: [Track]
}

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

    /// Splits a long lyric line into visual rows (~22 chars) so each wrapped visual line
    /// can cascade independently with staggered spring physics.
    func visualRows(maxCharsPerRow: Int = 22) -> [String] {
        let tokens = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard !tokens.isEmpty else { return [text] }
        var rows: [String] = []
        var current = ""

        for token in tokens {
            if current.isEmpty {
                current = token
            } else if current.count + 1 + token.count <= maxCharsPerRow {
                current += " " + token
            } else {
                rows.append(current)
                current = token
            }
        }
        if !current.isEmpty {
            rows.append(current)
        }
        return rows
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
