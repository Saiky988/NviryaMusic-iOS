import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @State private var selectedTab: Int = 0

    var body: some View {
        // TabView MUST be the direct root view so UIKit promotes UITabBarController
        // to span the full physical screen and native frosted glass headers & tab bars
        // bleed edge-to-edge behind the status bar and home indicator.
        // NOTE: Do NOT observe KeyboardObserver here — observing keyboard at the TabView root
        // forces SwiftUI to re-evaluate presented sheets & reset their NavigationStack on keyboard show!
        TabView(selection: $selectedTab) {
            HomeView()
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(0)

            DiscoverView()
                .tabItem {
                    Label("Discover", systemImage: "square.grid.2x2.fill")
                }
                .tag(1)

            LibraryView()
                .tabItem {
                    Label("Library", systemImage: "square.stack.fill")
                }
                .tag(2)

            SearchView()
                .tabItem {
                    Label("Search", systemImage: "magnifyingglass")
                }
                .tag(3)
        }
        .tint(Brand.accent)
        .overlay {
            if player.currentTrack != nil {
                NowPlayingOverlayHost()
                    .ignoresSafeArea()
            }
        }
        .animation(.spring(response: 0.44, dampingFraction: 0.86), value: player.isShowingNowPlaying)
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: player.currentTrack?.id)
    }
}
