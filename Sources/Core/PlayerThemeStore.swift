import Foundation
import SwiftUI

// MARK: - Mochy-Inspired Native iOS Player Themes & Studio Options

enum PlayerStyleMode: String, CaseIterable, Identifiable, Codable {
    case flagship
    case horizonDial
    case poster
    case timeline
    case lyricsFocus
    case ipod
    case bedside
    case bedsideTiles

    var id: String { rawValue }

    var title: String {
        switch self {
        case .flagship: return "Flagship"
        case .horizonDial: return "Horizon Dial"
        case .poster: return "Poster"
        case .timeline: return "Timeline"
        case .lyricsFocus: return "Lyrics Focus"
        case .ipod: return "iPod Classic"
        case .bedside: return "Bedside Clock"
        case .bedsideTiles: return "Bedside Tiles"
        }
    }

    var subtitle: String {
        switch self {
        case .flagship: return "Fluid glass, vinyl & turntable"
        case .horizonDial: return "Curved art horizon, radial dial & kinetic lyrics"
        case .poster: return "Full-bleed editorial poster & bold type"
        case .timeline: return "Time-coded ruler & studio deck"
        case .lyricsFocus: return "Kinetic synced lyrics front & center"
        case .ipod: return "Metallic click wheel & LCD"
        case .bedside: return "OLED nightstand clock"
        case .bedsideTiles: return "Modular OLED StandBy Bento tiles"
        }
    }

    var icon: String {
        switch self {
        case .flagship: return "sparkles.rectangle.stack"
        case .horizonDial: return "dial.high.fill"
        case .poster: return "photo.artframe"
        case .timeline: return "ruler"
        case .lyricsFocus: return "quote.bubble.fill"
        case .ipod: return "ipod"
        case .bedside: return "bed.double.fill"
        case .bedsideTiles: return "square.grid.2x2.fill"
        }
    }
}

enum PlayerCoverMode: String, CaseIterable, Identifiable, Codable {
    case fullBleed
    case floatingCard
    case vinylDisc
    case turntable

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fullBleed: return "Full Bleed"
        case .floatingCard: return "Card"
        case .vinylDisc: return "Vinyl Disc"
        case .turntable: return "Turntable"
        }
    }

    var icon: String {
        switch self {
        case .fullBleed: return "rectangle.inset.filled"
        case .floatingCard: return "square.fill"
        case .vinylDisc: return "opticaldisc"
        case .turntable: return "record.circle"
        }
    }
}

enum PlayerBackgroundMode: String, CaseIterable, Identifiable, Codable {
    case ambientBlur
    case coverGradient
    case darkGradient
    case oledBlack

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ambientBlur: return "Ambient Blur"
        case .coverGradient: return "Cover Tint"
        case .darkGradient: return "Graphite"
        case .oledBlack: return "OLED Black"
        }
    }
}

enum SeekBarVisualStyle: String, CaseIterable, Identifiable, Codable {
    case classic
    case wavy
    case plain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classic"
        case .wavy: return "Wavy"
        case .plain: return "Plain"
        }
    }
}

enum IpodFinish: String, CaseIterable, Identifiable, Codable {
    case silver
    case black
    case u2
    case trueDark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .silver: return "Silver"
        case .black: return "Space Black"
        case .u2: return "U2 Edition"
        case .trueDark: return "True Dark"
        }
    }
}

enum BedsideClockStyle: String, CaseIterable, Identifiable, Codable {
    case big
    case minimal
    case split

    var id: String { rawValue }

    var title: String {
        switch self {
        case .big: return "Big"
        case .minimal: return "Minimal"
        case .split: return "Split"
        }
    }
}

// MARK: - Cloud-Syncable Preferences Payload

struct SyncablePlayerPreferences: Codable {
    var playerStyle: String
    var coverMode: String
    var backgroundMode: String
    var seekBarStyle: String
    var ipodFinish: String
    var bedsideClock: String
    var transportFadeEnabled: Bool
    var lyricsGlobalOffset: Double
    var speedDialTracks: [Track]
}

// MARK: - PlayerThemeStore

@MainActor
final class PlayerThemeStore: ObservableObject {
    @Published var playerStyle: PlayerStyleMode = .flagship { didSet { persist() } }
    @Published var coverMode: PlayerCoverMode = .fullBleed { didSet { persist() } }
    @Published var backgroundMode: PlayerBackgroundMode = .ambientBlur { didSet { persist() } }
    @Published var seekBarStyle: SeekBarVisualStyle = .classic { didSet { persist() } }
    @Published var ipodFinish: IpodFinish = .silver { didSet { persist() } }
    @Published var bedsideClock: BedsideClockStyle = .big { didSet { persist() } }
    @Published var transportFadeEnabled: Bool = true { didSet { persist() } }
    @Published var lyricsGlobalOffset: Double = 0.0 { didSet { persist() } } // -5.0 ... +5.0 seconds
    @Published var trackLyricsOffsets: [String: Double] = [:] { didSet { persist() } }
    @Published var speedDialTracks: [Track] = [] { didSet { persist() } }

    var onPreferencesChanged: (() -> Void)?

    private var isRestoring = false
    private let defaultsKey = "nvirya_player_theme_store_v1"

    init() {
        restore()
    }

    func lyricsOffset(for trackId: String?) -> Double {
        guard let trackId, let specific = trackLyricsOffsets[trackId] else {
            return lyricsGlobalOffset
        }
        return specific
    }

    func setLyricsOffset(_ offset: Double, for trackId: String?) {
        let clamped = max(-5.0, min(5.0, (offset * 10.0).rounded() / 10.0))
        if let trackId {
            if abs(clamped) < 0.05 {
                trackLyricsOffsets.removeValue(forKey: trackId)
            } else {
                trackLyricsOffsets[trackId] = clamped
            }
        } else {
            lyricsGlobalOffset = clamped
        }
    }

    func isPinnedToSpeedDial(_ track: Track) -> Bool {
        speedDialTracks.contains(where: { $0.id == track.id })
    }

    func toggleSpeedDial(_ track: Track) {
        if let idx = speedDialTracks.firstIndex(where: { $0.id == track.id }) {
            speedDialTracks.remove(at: idx)
        } else {
            speedDialTracks.insert(track, at: 0)
            if speedDialTracks.count > 9 {
                speedDialTracks = Array(speedDialTracks.prefix(9))
            }
        }
    }

    func exportSyncPayload() -> SyncablePlayerPreferences {
        SyncablePlayerPreferences(
            playerStyle: playerStyle.rawValue,
            coverMode: coverMode.rawValue,
            backgroundMode: backgroundMode.rawValue,
            seekBarStyle: seekBarStyle.rawValue,
            ipodFinish: ipodFinish.rawValue,
            bedsideClock: bedsideClock.rawValue,
            transportFadeEnabled: transportFadeEnabled,
            lyricsGlobalOffset: lyricsGlobalOffset,
            speedDialTracks: speedDialTracks
        )
    }

    func applySyncedPreferences(_ payload: SyncablePlayerPreferences) {
        isRestoring = true
        defer { isRestoring = false }
        if let s = PlayerStyleMode(rawValue: payload.playerStyle) { playerStyle = s }
        if let c = PlayerCoverMode(rawValue: payload.coverMode) { coverMode = c }
        if let b = PlayerBackgroundMode(rawValue: payload.backgroundMode) { backgroundMode = b }
        if let sb = SeekBarVisualStyle(rawValue: payload.seekBarStyle) { seekBarStyle = sb }
        if let ip = IpodFinish(rawValue: payload.ipodFinish) { ipodFinish = ip }
        if let bc = BedsideClockStyle(rawValue: payload.bedsideClock) { bedsideClock = bc }
        transportFadeEnabled = payload.transportFadeEnabled
        lyricsGlobalOffset = max(-5.0, min(5.0, payload.lyricsGlobalOffset))
        if !payload.speedDialTracks.isEmpty {
            speedDialTracks = Array(payload.speedDialTracks.prefix(9))
        }
        saveLocalOnly()
    }

    private struct StoredState: Codable {
        var playerStyle: String
        var coverMode: String
        var backgroundMode: String
        var seekBarStyle: String
        var ipodFinish: String
        var bedsideClock: String
        var transportFadeEnabled: Bool
        var lyricsGlobalOffset: Double
        var trackLyricsOffsets: [String: Double]
        var speedDialTracks: [Track]
    }

    private func restore() {
        isRestoring = true
        defer { isRestoring = false }
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(StoredState.self, from: data) else {
            return
        }
        playerStyle = PlayerStyleMode(rawValue: decoded.playerStyle) ?? .flagship
        coverMode = PlayerCoverMode(rawValue: decoded.coverMode) ?? .fullBleed
        backgroundMode = PlayerBackgroundMode(rawValue: decoded.backgroundMode) ?? .ambientBlur
        seekBarStyle = SeekBarVisualStyle(rawValue: decoded.seekBarStyle) ?? .classic
        ipodFinish = IpodFinish(rawValue: decoded.ipodFinish) ?? .silver
        bedsideClock = BedsideClockStyle(rawValue: decoded.bedsideClock) ?? .big
        transportFadeEnabled = decoded.transportFadeEnabled
        lyricsGlobalOffset = decoded.lyricsGlobalOffset
        trackLyricsOffsets = decoded.trackLyricsOffsets
        speedDialTracks = decoded.speedDialTracks
    }

    private func saveLocalOnly() {
        let state = StoredState(
            playerStyle: playerStyle.rawValue,
            coverMode: coverMode.rawValue,
            backgroundMode: backgroundMode.rawValue,
            seekBarStyle: seekBarStyle.rawValue,
            ipodFinish: ipodFinish.rawValue,
            bedsideClock: bedsideClock.rawValue,
            transportFadeEnabled: transportFadeEnabled,
            lyricsGlobalOffset: lyricsGlobalOffset,
            trackLyricsOffsets: trackLyricsOffsets,
            speedDialTracks: speedDialTracks
        )
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    private func persist() {
        guard !isRestoring else { return }
        saveLocalOnly()
        onPreferencesChanged?()
    }
}
