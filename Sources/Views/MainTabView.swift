import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var keyboard: KeyboardObserver
    @State private var selectedTab: Int = 0
    @State private var nowPlayingDragProgress: CGFloat = 0
    @Namespace private var artworkMorphNS

    var body: some View {
        // TabView MUST be the direct root view (never wrapped inside a safe-area-bounded ZStack)
        // so UIKit promotes UITabBarController to span the full physical screen and lets native
        // frosted glass UINavigationBar & UITabBar bleed edge-to-edge behind the status bar
        // and home indicator with zero white safe-area strips.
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
                MiniPlayerBar(artworkNamespace: artworkMorphNS)
                    .padding(.bottom, 56)
                    .opacity(player.isShowingNowPlaying ? 0 : 1)
                    .allowsHitTesting(!player.isShowingNowPlaying)
            }
        }
        .overlay {
            if player.isShowingNowPlaying {
                NowPlayingSheet(
                    artworkNamespace: artworkMorphNS,
                    dragProgress: $nowPlayingDragProgress,
                    onDismiss: {
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                            player.isShowingNowPlaying = false
                            nowPlayingDragProgress = 0
                        }
                    }
                )
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.44, dampingFraction: 0.86), value: player.isShowingNowPlaying)
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: player.currentTrack?.id)
        .animation(.easeOut(duration: 0.2), value: keyboard.isVisible)
    }
}
