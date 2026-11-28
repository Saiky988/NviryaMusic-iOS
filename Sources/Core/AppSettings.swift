import Foundation
import SwiftUI

@MainActor
final class AppSettings: ObservableObject {
    @Published var theme: AppTheme {
        didSet { defaults.set(theme.rawValue, forKey: Keys.theme) }
    }
    @Published var accentTint: AccentTint {
        didSet { defaults.set(accentTint.rawValue, forKey: Keys.accentTint) }
    }
    @Published var audioQuality: AudioQuality {
        didSet { defaults.set(audioQuality.rawValue, forKey: Keys.audioQuality) }
    }
    @Published var dynamicArtworkGlow: Bool {
        didSet { defaults.set(dynamicArtworkGlow, forKey: Keys.dynamicArtworkGlow) }
    }
    @Published var glassBlurIntensity: Double {
        didSet { defaults.set(glassBlurIntensity, forKey: Keys.glassBlurIntensity) }
    }
    @Published var lyricsBlurInactive: Bool {
        didSet { defaults.set(lyricsBlurInactive, forKey: Keys.lyricsBlurInactive) }
    }
    @Published var hapticsEnabled: Bool {
        didSet {
            defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled)
            Haptics.isEnabled = hapticsEnabled
        }
    }
    @Published var lyricsFontSize: LyricsFontSize {
        didSet { defaults.set(lyricsFontSize.rawValue, forKey: Keys.lyricsFontSize) }
    }
    @Published var lyricsProviderOrder: [LyricsProvider] {
        didSet {
            defaults.set(lyricsProviderOrder.map(\.rawValue), forKey: Keys.lyricsProviderOrder)
        }
    }
    @Published var disabledLyricsProviders: Set<LyricsProvider> {
        didSet {
            defaults.set(disabledLyricsProviders.map(\.rawValue), forKey: Keys.disabledLyricsProviders)
        }
    }

    var activeLyricsProviders: [LyricsProvider] {
        lyricsProviderOrder.filter { !disabledLyricsProviders.contains($0) }
    }

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let theme = "mochy_app_theme"
        static let accentTint = "mochy_accent_tint"
        static let audioQuality = "mochy_audio_quality"
        static let dynamicArtworkGlow = "mochy_dynamic_glow"
        static let glassBlurIntensity = "mochy_glass_blur"
        static let lyricsBlurInactive = "mochy_lyrics_blur"
        static let hapticsEnabled = "mochy_haptics_enabled"
        static let lyricsFontSize = "mochy_lyrics_font_size"
        static let lyricsProviderOrder = "mochy_lyrics_provider_order"
        static let disabledLyricsProviders = "mochy_lyrics_providers_disabled"
    }

    init() {
        let d = UserDefaults.standard
        self.theme = AppTheme(rawValue: d.string(forKey: Keys.theme) ?? "") ?? .system
        self.accentTint = AccentTint(rawValue: d.string(forKey: Keys.accentTint) ?? "") ?? .appleRed
        self.audioQuality = AudioQuality(rawValue: d.string(forKey: Keys.audioQuality) ?? "") ?? .high
        self.dynamicArtworkGlow = d.object(forKey: Keys.dynamicArtworkGlow) as? Bool ?? true
        let savedBlur = d.object(forKey: Keys.glassBlurIntensity) as? Double ?? 1.0
        self.glassBlurIntensity = min(max(savedBlur, 0.5), 1.4)
        self.lyricsBlurInactive = d.object(forKey: Keys.lyricsBlurInactive) as? Bool ?? true
        let haptics = d.object(forKey: Keys.hapticsEnabled) as? Bool ?? true
        self.hapticsEnabled = haptics
        Haptics.isEnabled = haptics
        self.lyricsFontSize = LyricsFontSize(rawValue: d.string(forKey: Keys.lyricsFontSize) ?? "") ?? .standard

        if let rawOrder = d.stringArray(forKey: Keys.lyricsProviderOrder) {
            var decoded = rawOrder.compactMap(LyricsProvider.init(rawValue:))
            for provider in LyricsProvider.allCases where !decoded.contains(provider) {
                decoded.append(provider)
            }
            self.lyricsProviderOrder = decoded
        } else {
            self.lyricsProviderOrder = LyricsProvider.allCases
        }

        if let rawDisabled = d.stringArray(forKey: Keys.disabledLyricsProviders) {
            self.disabledLyricsProviders = Set(rawDisabled.compactMap(LyricsProvider.init(rawValue:)))
        } else {
            self.disabledLyricsProviders = []
        }
    }

    func isProviderEnabled(_ provider: LyricsProvider) -> Bool {
        !disabledLyricsProviders.contains(provider)
    }

    func setProvider(_ provider: LyricsProvider, enabled: Bool) {
        if enabled {
            disabledLyricsProviders.remove(provider)
        } else {
            disabledLyricsProviders.insert(provider)
        }
    }

    func moveLyricsProviders(from source: IndexSet, to destination: Int) {
        lyricsProviderOrder.move(fromOffsets: source, toOffset: destination)
    }
}
