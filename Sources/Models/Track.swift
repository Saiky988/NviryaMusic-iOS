import Foundation
import SwiftUI

struct Track: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let album: String?
    let durationSeconds: Int?
    let thumbnailURL: String?

    var highResArtworkURL: URL? {
        guard let raw = thumbnailURL, !raw.isEmpty else { return nil }
        if raw.contains("lh3.googleusercontent.com") || raw.contains("yt3.ggpht.com") {
            let upgraded = raw.replacingOccurrences(
                of: #"=w\d+-h\d+[^&]*"#,
                with: "=w600-h600-l90-rj",
                options: .regularExpression
            )
            return URL(string: upgraded)
        }
        return URL(string: raw)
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

struct LibraryBackup: Codable {
    let version: Int
    let exportedAt: Date
    let favorites: [Track]
    let playlists: [Playlist]
    let recentlyPlayed: [Track]
    let recentSearches: [String]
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
}

struct LyricLine: Identifiable, Hashable, Sendable {
    let id: Int
    let time: TimeInterval
    let text: String
}

struct LyricsResult: Equatable, Sendable {
    let lines: [LyricLine]
    let isSynced: Bool
    let provider: String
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

enum AppTheme: String, CaseIterable, Identifiable, Codable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum AccentTint: String, CaseIterable, Identifiable, Codable {
    case appleRed
    case indigo
    case emerald
    case amber
    case rose

    var id: String { rawValue }

    var label: String {
        switch self {
        case .appleRed: return "Apple Red"
        case .indigo: return "Indigo"
        case .emerald: return "Emerald"
        case .amber: return "Amber"
        case .rose: return "Rose"
        }
    }

    var color: Color {
        switch self {
        case .appleRed: return Color(red: 0.98, green: 0.18, blue: 0.28)
        case .indigo: return Color(red: 0.35, green: 0.34, blue: 0.84)
        case .emerald: return Color(red: 0.06, green: 0.72, blue: 0.51)
        case .amber: return Color(red: 0.96, green: 0.62, blue: 0.04)
        case .rose: return Color(red: 0.95, green: 0.25, blue: 0.55)
        }
    }
}

enum AudioQuality: String, CaseIterable, Identifiable, Codable, Sendable {
    case high
    case balanced
    case dataSaver

    var id: String { rawValue }

    var label: String {
        switch self {
        case .high: return "High (256kbps AAC)"
        case .balanced: return "Balanced (128kbps)"
        case .dataSaver: return "Data Saver (64kbps)"
        }
    }

    var shortLabel: String {
        switch self {
        case .high: return "256 kbps"
        case .balanced: return "128 kbps"
        case .dataSaver: return "64 kbps"
        }
    }

    var targetBitrate: Int {
        switch self {
        case .high: return 256_000
        case .balanced: return 135_000
        case .dataSaver: return 68_000
        }
    }
}

enum LyricsFontSize: String, CaseIterable, Identifiable, Codable {
    case compact
    case standard
    case large

    var id: String { rawValue }

    var label: String {
        switch self {
        case .compact: return "Compact"
        case .standard: return "Standard"
        case .large: return "Large"
        }
    }

    var activeSize: CGFloat {
        switch self {
        case .compact: return 21
        case .standard: return 25
        case .large: return 30
        }
    }

    var inactiveSize: CGFloat {
        switch self {
        case .compact: return 18
        case .standard: return 21
        case .large: return 25
        }
    }
}

enum LyricsProvider: String, CaseIterable, Identifiable, Codable, Sendable {
    case lrcLib
    case simpMusic
    case musixmatch

    var id: String { rawValue }

    var label: String {
        switch self {
        case .lrcLib: return "LRCLIB"
        case .simpMusic: return "SimpMusic"
        case .musixmatch: return "Musixmatch"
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
        case .minutes(let m): return "\(m) minutes"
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
