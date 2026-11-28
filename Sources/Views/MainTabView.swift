import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var keyboard: KeyboardObserver
    @State private var selectedTab: Int = 0
    @State private var nowPlayingDragProgress: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let safeBottom = geo.safeAreaInsets.bottom

            ZStack {
                Color(uiColor: .systemBackground)
                    .ignoresSafeArea()

                if player.isShowingNowPlaying {
                    Color.black
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                ZStack(alignment: .bottom) {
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

                    if player.currentTrack != nil && !keyboard.isVisible && !player.isShowingNowPlaying {
                        MiniPlayerBar()
                            .padding(.bottom, safeBottom + 56)
                    }
                }
                .ignoresSafeArea()
                .clipShape(RoundedRectangle(
                    cornerRadius: player.isShowingNowPlaying ? max(0, 22 * (1 - nowPlayingDragProgress)) : 0,
                    style: .continuous
                ))
                .scaleEffect(
                    player.isShowingNowPlaying ? (0.93 + 0.07 * nowPlayingDragProgress) : 1.0
                )
                .overlay(
                    Color.black
                        .opacity(player.isShowingNowPlaying ? Double(0.35 * (1 - nowPlayingDragProgress)) : 0)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                )

                if player.isShowingNowPlaying {
                    NowPlayingSheet(
                        dragProgress: $nowPlayingDragProgress,
                        onDismiss: {
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.88)) {
                                player.isShowingNowPlaying = false
                                nowPlayingDragProgress = 0
                            }
                        }
                    )
                    .ignoresSafeArea()
                    .transition(.move(edge: .bottom))
                    .zIndex(10)
                }
            }
            .animation(.spring(response: 0.38, dampingFraction: 0.86), value: player.isShowingNowPlaying)
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: player.currentTrack?.id)
            .animation(.easeOut(duration: 0.2), value: keyboard.isVisible)
        }
    }
}
