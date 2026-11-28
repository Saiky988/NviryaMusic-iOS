import SwiftUI
import UIKit

@main
struct NviryaMusicApp: App {
    @StateObject private var library: LibraryStore
    @StateObject private var player: AudioPlayerManager
    @StateObject private var keyboard = KeyboardObserver()

    init() {
        let store = LibraryStore()
        _library = StateObject(wrappedValue: store)
        _player = StateObject(wrappedValue: AudioPlayerManager(library: store))
        Self.configureSystemChromeAppearance()
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(library)
                .environmentObject(player)
                .environmentObject(keyboard)
                .tint(Brand.accent)
        }
    }

    private static func configureSystemChromeAppearance() {
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithDefaultBackground()
        tabAppearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial)
        tabAppearance.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.16)
        tabAppearance.shadowColor = UIColor.label.withAlphaComponent(0.08)
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithDefaultBackground()
        navAppearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial)
        navAppearance.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.14)
        navAppearance.shadowColor = UIColor.label.withAlphaComponent(0.06)
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance = navAppearance
    }
}
