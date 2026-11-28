import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var keyboard: KeyboardObserver
    @State private var selectedTab: Int = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                HomeView()
                    .tabItem {
                        Label("Home", systemImage: "house.fill")
                    }
                    .tag(0)

                SearchView()
                    .tabItem {
                        Label("Search", systemImage: "magnifyingglass")
                    }
                    .tag(1)

                LibraryView()
                    .tabItem {
                        Label("Library", systemImage: "music.note.list")
                    }
                    .tag(2)

                SettingsView()
                    .tabItem {
                        Label("Settings", systemImage: "slider.horizontal.3")
                    }
                    .tag(3)
            }
            .tint(settings.accentTint.color)

            if player.currentTrack != nil && !keyboard.isVisible {
                MiniPlayerBar()
                    .padding(.bottom, 52)
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: player.currentTrack?.id)
        .animation(.easeOut(duration: 0.22), value: keyboard.isVisible)
        .sheet(isPresented: $player.isShowingNowPlaying) {
            NowPlayingSheet()
                .presentationDragIndicator(.visible)
        }
    }
}
