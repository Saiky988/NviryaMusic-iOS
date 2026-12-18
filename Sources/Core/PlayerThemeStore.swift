import Foundation
import SwiftUI

// MARK: - Complete Mochy Player Themes & Lyrics Styles

enum PlayerStyleMode: String, CaseIterable, Identifiable, Codable {
    case flagship
    case horizonDial
    case turntable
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
        case .horizonDial: return "Cover Ring"
        case .turntable: return "Turntable"
        case .poster: return "Poster"
        case .timeline: return "Timeline"
        case .lyricsFocus: return "Lyrics"
        case .ipod: return "iPod"
        case .bedside: return "Bedside"
        case .bedsideTiles: return "Bedside Tiles"
        }
    }

    var subtitle: String {
        switch self {
        case .flagship: return "Frosted cover fade, ambient backdrop & kinetic lyrics"
        case .horizonDial: return "Circular cover rim with live beat visualizer & curved seek arc"
        case .turntable: return "Full-size vinyl platter with articulated tonearm"
        case .poster: return "Full-bleed editorial artwork & bold typography"
        case .timeline: return "Time-coded moving ruler & studio transport"
        case .lyricsFocus: return "Kinetic synced lyrics front and center"
        case .ipod: return "Classic metallic click wheel & recessed LCD"
        case .bedside: return "Pure black OLED nightstand clock"
        case .bedsideTiles: return "Modular OLED StandBy Bento tiles"
        }
    }

    var icon: String {
        switch self {
        case .flagship: return "sparkles.rectangle.stack"
        case .horizonDial: return "waveform.circle"
        case .turntable: return "record.circle"
        case .poster: return "photo.artframe"
        case .timeline: return "ruler"
        case .lyricsFocus: return "quote.bubble"
        case .ipod: return "ipod"
        case .bedside: return "bed.double"
        case .bedsideTiles: return "square.grid.2x2"
        }
    }
}

enum LyricsAnimationMode: String, CaseIterable, Identifiable, Codable {
    case mochyMotion
    case appleFocus
    case karaokeGlow
    case metroBold
    case fadeMinimal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mochyMotion: return "Mochy Motion"
        case .appleFocus: return "Apple Focus"
        case .karaokeGlow: return "Karaoke Glow"
        case .metroBold: return "Metro Bold"
        case .fadeMinimal: return "Fade"
        }
    }

    var subtitle: String {
        switch self {
        case .mochyMotion: return "Lines rise cleanly with soft glow & interlude dots"
        case .appleFocus: return "Depth blur on inactive lines with smooth scale"
        case .karaokeGlow: return "Bright highlight sweep across the active line"
        case .metroBold: return "Editorial high-contrast oversized typography"
        case .fadeMinimal: return "Calm opacity transition without blur"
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
        case .ambientBlur: return "Ambient"
        case .coverGradient: return "Cover Gradient"
        case .darkGradient: return "Dark Solid"
        case .oledBlack: return "Pure Black"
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
        case .classic: return "Default"
        case .wavy: return "Wavy"
        case .plain: return "Slim"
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
        case .silver: return "Classic Silver"
        case .black: return "Midnight Black"
        case .u2: return "U2 Red Wheel"
        case .trueDark: return "True OLED Dark"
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

struct SpeedDialTrack: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let artworkURL: String?
}

@MainActor
struct SyncablePlayerPreferences: Codable, Equatable {
    var playerStyle: String?
    var lyricsStyle: String?
    var coverMode: String?
    var backgroundMode: String?
    var seekBarStyle: String?
    var ipodFinish: String?
    var bedsideClock: String?
    var transportFadeEnabled: Bool?
    var beatVisualizerEnabled: Bool?
    var launchIntroEnabled: Bool?
    var lyricsCentered: Bool?
    var lyricsInterludeDots: Bool?
    var lyricsFontScale: Double?
    var globalLyricsOffset: Double?
    var trackLyricsOffsets: [String: Double]?
    var speedDialTracks: [SpeedDialTrack]?
}

final class PlayerThemeStore: ObservableObject {
    static let shared = PlayerThemeStore()

    @Published var playerStyle: PlayerStyleMode {
        didSet { save() }
    }
    @Published var lyricsStyle: LyricsAnimationMode {
        didSet { save() }
    }
    @Published var coverMode: PlayerCoverMode {
        didSet { save() }
    }
    @Published var backgroundMode: PlayerBackgroundMode {
        didSet { save() }
    }
    @Published var seekBarStyle: SeekBarVisualStyle {
        didSet { save() }
    }
    @Published var ipodFinish: IpodFinish {
        didSet { save() }
    }
    @Published var bedsideClock: BedsideClockStyle {
        didSet { save() }
    }
    @Published var transportFadeEnabled: Bool {
        didSet { save() }
    }
    @Published var beatVisualizerEnabled: Bool {
        didSet { save() }
    }
    @Published var launchIntroEnabled: Bool {
        didSet { save() }
    }
    @Published var lyricsCentered: Bool {
        didSet { save() }
    }
    @Published var lyricsInterludeDots: Bool {
        didSet { save() }
    }
    @Published var lyricsFontScale: Double {
        didSet { save() }
    }
    @Published var globalLyricsOffset: Double {
        didSet { save() }
    }
    @Published var trackLyricsOffsets: [String: Double] {
        didSet { save() }
    }
    @Published var speedDialTracks: [SpeedDialTrack] {
        didSet { save() }
    }

    private let storageKey = "nvirya_player_theme_studio_v2"

    private struct Snapshot: Codable {
        var playerStyle: PlayerStyleMode
        var lyricsStyle: LyricsAnimationMode?
        var coverMode: PlayerCoverMode
        var backgroundMode: PlayerBackgroundMode
        var seekBarStyle: SeekBarVisualStyle
        var ipodFinish: IpodFinish
        var bedsideClock: BedsideClockStyle
        var transportFadeEnabled: Bool
        var beatVisualizerEnabled: Bool?
        var launchIntroEnabled: Bool?
        var lyricsCentered: Bool?
        var lyricsInterludeDots: Bool?
        var lyricsFontScale: Double?
        var globalLyricsOffset: Double
        var trackLyricsOffsets: [String: Double]
        var speedDialTracks: [SpeedDialTrack]
    }

    var onPreferencesChanged: (() -> Void)?

    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let snap = try? JSONDecoder().decode(Snapshot.self, from: data) {
            self.playerStyle = snap.playerStyle
            self.lyricsStyle = snap.lyricsStyle ?? .mochyMotion
            self.coverMode = snap.coverMode
            self.backgroundMode = snap.backgroundMode
            self.seekBarStyle = snap.seekBarStyle
            self.ipodFinish = snap.ipodFinish
            self.bedsideClock = snap.bedsideClock
            self.transportFadeEnabled = snap.transportFadeEnabled
            self.beatVisualizerEnabled = snap.beatVisualizerEnabled ?? true
            self.launchIntroEnabled = snap.launchIntroEnabled ?? true
            self.lyricsCentered = snap.lyricsCentered ?? false
            self.lyricsInterludeDots = snap.lyricsInterludeDots ?? true
            self.lyricsFontScale = snap.lyricsFontScale ?? 1.0
            self.globalLyricsOffset = snap.globalLyricsOffset
            self.trackLyricsOffsets = snap.trackLyricsOffsets
            self.speedDialTracks = snap.speedDialTracks
        } else {
            self.playerStyle = .flagship
            self.lyricsStyle = .mochyMotion
            self.coverMode = .fullBleed
            self.backgroundMode = .ambientBlur
            self.seekBarStyle = .wavy
            self.ipodFinish = .silver
            self.bedsideClock = .big
            self.transportFadeEnabled = true
            self.beatVisualizerEnabled = true
            self.launchIntroEnabled = true
            self.lyricsCentered = false
            self.lyricsInterludeDots = true
            self.lyricsFontScale = 1.0
            self.globalLyricsOffset = 0
            self.trackLyricsOffsets = [:]
            self.speedDialTracks = []
        }
    }

    func lyricsOffset(for trackID: String?) -> Double {
        if let id = trackID, let specific = trackLyricsOffsets[id] {
            return specific
        }
        return globalLyricsOffset
    }

    func setLyricsOffset(_ value: Double, for trackID: String?) {
        let clamped = max(-5.0, min(5.0, (value * 10).rounded() / 10))
        if let id = trackID {
            if abs(clamped) < 0.01 {
                trackLyricsOffsets.removeValue(forKey: id)
            } else {
                trackLyricsOffsets[id] = clamped
            }
        } else {
            globalLyricsOffset = clamped
        }
    }

    func isPinnedToSpeedDial(_ trackID: String) -> Bool {
        speedDialTracks.contains(where: { $0.id == trackID })
    }

    func isPinnedToSpeedDial(_ track: Track) -> Bool {
        isPinnedToSpeedDial(track.id)
    }

    func toggleSpeedDial(_ track: Track) {
        toggleSpeedDial(track: track)
    }

    func toggleSpeedDial(track: Track) {
        if let idx = speedDialTracks.firstIndex(where: { $0.id == track.id }) {
            speedDialTracks.remove(at: idx)
        } else {
            let item = SpeedDialTrack(
                id: track.id,
                title: track.title,
                artist: track.artist,
                artworkURL: track.highResArtworkCandidates.first?.absoluteString
            )
            speedDialTracks.insert(item, at: 0)
            if speedDialTracks.count > 9 {
                speedDialTracks = Array(speedDialTracks.prefix(9))
            }
        }
    }

    func exportPreferencesPayload() -> [String: Any] {
        [
            "playerStyle": playerStyle.rawValue,
            "lyricsStyle": lyricsStyle.rawValue,
            "coverMode": coverMode.rawValue,
            "backgroundMode": backgroundMode.rawValue,
            "seekBarStyle": seekBarStyle.rawValue,
            "ipodFinish": ipodFinish.rawValue,
            "bedsideClock": bedsideClock.rawValue,
            "transportFadeEnabled": transportFadeEnabled,
            "beatVisualizerEnabled": beatVisualizerEnabled,
            "launchIntroEnabled": launchIntroEnabled,
            "lyricsCentered": lyricsCentered,
            "lyricsInterludeDots": lyricsInterludeDots,
            "lyricsFontScale": lyricsFontScale,
            "globalLyricsOffset": globalLyricsOffset
        ]
    }

    func exportSyncPayload() -> SyncablePlayerPreferences {
        SyncablePlayerPreferences(
            playerStyle: playerStyle.rawValue,
            lyricsStyle: lyricsStyle.rawValue,
            coverMode: coverMode.rawValue,
            backgroundMode: backgroundMode.rawValue,
            seekBarStyle: seekBarStyle.rawValue,
            ipodFinish: ipodFinish.rawValue,
            bedsideClock: bedsideClock.rawValue,
            transportFadeEnabled: transportFadeEnabled,
            beatVisualizerEnabled: beatVisualizerEnabled,
            launchIntroEnabled: launchIntroEnabled,
            lyricsCentered: lyricsCentered,
            lyricsInterludeDots: lyricsInterludeDots,
            lyricsFontScale: lyricsFontScale,
            globalLyricsOffset: globalLyricsOffset,
            trackLyricsOffsets: trackLyricsOffsets,
            speedDialTracks: speedDialTracks
        )
    }

    func applySyncedPreferences(_ prefs: SyncablePlayerPreferences) {
        if let raw = prefs.playerStyle, let v = PlayerStyleMode(rawValue: raw) { playerStyle = v }
        if let raw = prefs.lyricsStyle, let v = LyricsAnimationMode(rawValue: raw) { lyricsStyle = v }
        if let raw = prefs.coverMode, let v = PlayerCoverMode(rawValue: raw) { coverMode = v }
        if let raw = prefs.backgroundMode, let v = PlayerBackgroundMode(rawValue: raw) { backgroundMode = v }
        if let raw = prefs.seekBarStyle, let v = SeekBarVisualStyle(rawValue: raw) { seekBarStyle = v }
        if let raw = prefs.ipodFinish, let v = IpodFinish(rawValue: raw) { ipodFinish = v }
        if let raw = prefs.bedsideClock, let v = BedsideClockStyle(rawValue: raw) { bedsideClock = v }
        if let v = prefs.transportFadeEnabled { transportFadeEnabled = v }
        if let v = prefs.beatVisualizerEnabled { beatVisualizerEnabled = v }
        if let v = prefs.launchIntroEnabled { launchIntroEnabled = v }
        if let v = prefs.lyricsCentered { lyricsCentered = v }
        if let v = prefs.lyricsInterludeDots { lyricsInterludeDots = v }
        if let v = prefs.lyricsFontScale { lyricsFontScale = v }
        if let v = prefs.globalLyricsOffset { globalLyricsOffset = v }
        if let v = prefs.trackLyricsOffsets { trackLyricsOffsets = v }
        if let v = prefs.speedDialTracks { speedDialTracks = v }
    }

    private func save() {
        let snap = Snapshot(
            playerStyle: playerStyle,
            lyricsStyle: lyricsStyle,
            coverMode: coverMode,
            backgroundMode: backgroundMode,
            seekBarStyle: seekBarStyle,
            ipodFinish: ipodFinish,
            bedsideClock: bedsideClock,
            transportFadeEnabled: transportFadeEnabled,
            beatVisualizerEnabled: beatVisualizerEnabled,
            launchIntroEnabled: launchIntroEnabled,
            lyricsCentered: lyricsCentered,
            lyricsInterludeDots: lyricsInterludeDots,
            lyricsFontScale: lyricsFontScale,
            globalLyricsOffset: globalLyricsOffset,
            trackLyricsOffsets: trackLyricsOffsets,
            speedDialTracks: speedDialTracks
        )
        if let data = try? JSONEncoder().encode(snap) {
            UserDefaults.standard.set(data, forKey: storageKey)
        onPreferencesChanged?()
        }
    }
}
