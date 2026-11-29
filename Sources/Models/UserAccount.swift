import Foundation

struct NviryaUser: Codable, Identifiable, Equatable, Sendable {
    let id: String
    var username: String
    var displayName: String
    var avatarURL: String?
    var updatedAt: Int64

    var initials: String {
        let parts = displayName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ")
            .filter { !$0.isEmpty }
        if parts.count >= 2, let first = parts.first?.first, let last = parts.last?.first {
            return String([first, last]).uppercased()
        }
        let cleaned = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.count >= 2 {
            return String(cleaned.prefix(2)).uppercased()
        }
        return cleaned.isEmpty ? "NV" : cleaned.uppercased()
    }
}

struct DeviceSession: Codable, Identifiable, Equatable, Sendable {
    let tokenPrefix: String
    let deviceName: String
    let platform: String
    let lastActiveAt: Int64
    let createdAt: Int64?
    let isCurrent: Bool

    var id: String { tokenPrefix }

    var iconName: String {
        switch platform.lowercased() {
        case "windows": return "desktopcomputer"
        case "android": return "smartphone"
        default: return "iphone"
        }
    }

    var formattedLastActive: String {
        let date = Date(timeIntervalSince1970: TimeInterval(lastActiveAt) / 1000.0)
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

struct DevicePairingInitResponse: Codable, Sendable {
    let deviceSecret: String
    let userCode: String
    let qrPayload: String
    let expiresIn: Int
}

struct DevicePairingPollResponse: Codable, Sendable {
    let status: String
    let token: String?
    let user: NviryaUser?
}

struct DevicePairingLookupResponse: Codable, Sendable {
    let userCode: String
    let deviceName: String
    let platform: String
}

struct SyncPayload: Codable, Equatable {
    var favorites: [Track]
    var playlists: [Playlist]
    var savedAlbums: [SavedAlbum]?
    var history: [Track]
    var lyricsOffsets: [String: TimeInterval]
    var updatedAt: Int64
}
