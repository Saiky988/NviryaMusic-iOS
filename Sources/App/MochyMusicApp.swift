import SwiftUI

@main
struct MochyMusicApp: App {
    @StateObject private var library = LibraryStore()
    @StateObject private var player: AudioPlayerManager
    @AppStorage("mochy_app_theme") private var themeRaw: String = AppTheme.system.rawValue

    init() {
        let store = LibraryStore()
        _library = StateObject(wrappedValue: store)
        _player = StateObject(wrappedValue: AudioPlayerManager(library: store))
    }

    private var selectedTheme: AppTheme {
        AppTheme(rawValue: themeRaw) ?? .system
    }

    var body: some Scene {
        WindowGroup {
            MainTabView(selectedThemeRaw: $themeRaw)
                .environmentObject(library)
                .environmentObject(player)
                .preferredColorScheme(selectedTheme.colorScheme)
                .tint(Color(red: 0.98, green: 0.18, blue: 0.28))
        }
    }
}
