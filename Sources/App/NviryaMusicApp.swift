import SwiftUI
import UIKit

final class NviryaAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        .portrait
    }
}

@main
struct NviryaMusicApp: App {
    @UIApplicationDelegateAdaptor(NviryaAppDelegate.self) private var appDelegate
    @StateObject private var library: LibraryStore
    @StateObject private var player: AudioPlayerManager
    @StateObject private var account: AccountManager
    @StateObject private var keyboard = KeyboardObserver()

    init() {
        let store = LibraryStore()
        _library = StateObject(wrappedValue: store)
        _player = StateObject(wrappedValue: AudioPlayerManager(library: store))
        _account = StateObject(wrappedValue: AccountManager(library: store))
        Self.configureNativeGlassBars()
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(library)
                .environmentObject(player)
                .environmentObject(account)
                .environmentObject(keyboard)
                .tint(Brand.accent)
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
