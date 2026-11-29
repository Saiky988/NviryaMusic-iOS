import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var keyboard: KeyboardObserver
    @State private var selectedTab: Int = 0
    @State private var miniArtworkFrame: CGRect = .zero

    var body: some View {
        // TabView MUST be the direct root view so UIKit promotes UITabBarController
        // to span the full physical screen and native frosted glass headers & tab bars
        // bleed edge-to-edge behind the status bar and home indicator.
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
        .overlay(alignment: .bottom) {
            if player.currentTrack != nil && !keyboard.isVisible {
                MiniPlayerBar()
                    .padding(.bottom, 56)
                    .opacity(player.isShowingNowPlaying ? 0 : 1)
                    .allowsHitTesting(!player.isShowingNowPlaying)
            }
        }
        .onPreferenceChange(MiniArtworkFrameKey.self) { frame in
            if frame.width > 0 && frame.height > 0 {
                miniArtworkFrame = frame
            }
        }
        .overlay {
            if player.currentTrack != nil {
                NowPlayingOverlayHost(
                    miniArtworkFrame: miniArtworkFrame,
                    hideMiniArtwork: keyboard.isVisible && !player.isShowingNowPlaying
                )
                .ignoresSafeArea()
            }
        }
        .animation(.spring(response: 0.44, dampingFraction: 0.86), value: player.isShowingNowPlaying)
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: player.currentTrack?.id)
        .animation(.easeOut(duration: 0.2), value: keyboard.isVisible)
    }
}
