import SwiftUI

@main
struct NviryaMusicApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var library: LibraryStore
    @StateObject private var player: AudioPlayerManager
    @StateObject private var keyboard = KeyboardObserver()

    init() {
        let appSettings = AppSettings()
        let store = LibraryStore()
        _settings = StateObject(wrappedValue: appSettings)
        _library = StateObject(wrappedValue: store)
        _player = StateObject(wrappedValue: AudioPlayerManager(library: store, settings: appSettings))
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(settings)
                .environmentObject(library)
                .environmentObject(player)
                .environmentObject(keyboard)
                .preferredColorScheme(settings.theme.colorScheme)
                .tint(settings.accentTint.color)
        }
    }
}
