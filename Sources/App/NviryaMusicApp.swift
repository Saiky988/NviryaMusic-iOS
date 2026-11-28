import SwiftUI

@main
struct NviryaMusicApp: App {
    @StateObject private var library: LibraryStore
    @StateObject private var player: AudioPlayerManager
    @StateObject private var keyboard = KeyboardObserver()

    init() {
        let store = LibraryStore()
        _library = StateObject(wrappedValue: store)
        _player = StateObject(wrappedValue: AudioPlayerManager(library: store))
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
}
