import SwiftUI
import UIKit

final class NviryaAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        [.portrait, .landscapeLeft, .landscapeRight]
    }
}

@main
struct NviryaMusicApp: App {
    @UIApplicationDelegateAdaptor(NviryaAppDelegate.self) private var appDelegate
    @StateObject private var library: LibraryStore
    @StateObject private var downloads: DownloadManager
    @StateObject private var audioFX: AudioFXManager
    @StateObject private var player: AudioPlayerManager
    @StateObject private var account: AccountManager
    @StateObject private var theme: PlayerThemeStore
    @StateObject private var stats: ListeningStatsStore
    @StateObject private var keyboard = KeyboardObserver()

    init() {
        let store = LibraryStore()
        let downloadStore = DownloadManager()
        let fxStore = AudioFXManager()
        let playerStore = AudioPlayerManager(library: store, downloads: downloadStore, audioFX: fxStore)
        let accountStore = AccountManager(library: store)
        let themeStore = PlayerThemeStore()
        let statsStore = ListeningStatsStore()

        playerStore.onTrackStarted = { [weak statsStore] track in
            statsStore?.recordPlay(track: track)
        }
        playerStore.externalLyricsOffsetProvider = { [weak themeStore] trackId in
            themeStore?.lyricsOffset(for: trackId) ?? 0
        }
        statsStore.onScrobble = { [weak accountStore] record in
            Task {
                await accountStore?.scrobbleListeningEvent(record)
            }
        }
        themeStore.onPreferencesChanged = { [weak accountStore, weak themeStore, weak playerStore] in
            guard let themeStore else { return }
            let currentId = playerStore?.currentTrack?.id
            playerStore?.syncExternalLyricsOffset(themeStore.lyricsOffset(for: currentId))
            accountStore?.scheduleDebouncedPreferencesSync(themeStore.exportSyncPayload())
        }

        _library = StateObject(wrappedValue: store)
        _downloads = StateObject(wrappedValue: downloadStore)
        _audioFX = StateObject(wrappedValue: fxStore)
        _player = StateObject(wrappedValue: playerStore)
        _account = StateObject(wrappedValue: accountStore)
        _theme = StateObject(wrappedValue: themeStore)
        _stats = StateObject(wrappedValue: statsStore)
        Self.configureNativeGlassBars()
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(\.colorScheme, .dark)
                .environmentObject(library)
                .environmentObject(downloads)
                .environmentObject(audioFX)
                .environmentObject(player)
                .environmentObject(account)
                .environmentObject(theme)
                .environmentObject(stats)
                .environmentObject(keyboard)
                .tint(Brand.accent)
                .task {
                    if account.isSignedIn, let remote = await account.pullPreferences() {
                        theme.applySyncedPreferences(remote)
                    }
                }
        }
    }

    /// Ensures native iOS frosted glass bars extend seamlessly into the top status bar
    /// and bottom home indicator safe zones without opaque white cutoffs.
    private static func configureNativeGlassBars() {
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithDefaultBackground()
        tabAppearance.backgroundEffect = UIBlurEffect(style: .systemChromeMaterial)
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithDefaultBackground()
        navAppearance.backgroundEffect = UIBlurEffect(style: .systemChromeMaterial)
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance = navAppearance
    }
}
