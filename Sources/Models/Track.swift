import Foundation
import SwiftUI

enum Brand {
    static let accent = Color(red: 0.98, green: 0.18, blue: 0.28)
}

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
