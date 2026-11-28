import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var player: AudioPlayerManager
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

                LibraryView()
                    .tabItem {
                        Label("Library", systemImage: "square.stack.fill")
                    }
                    .tag(1)

                SearchView()
                    .tabItem {
                        Label("Search", systemImage: "magnifyingglass")
                    }
                    .tag(2)
            }
            .tint(Brand.accent)

            if player.currentTrack != nil && !keyboard.isVisible {
                MiniPlayerBar()
                    .padding(.bottom, 52)
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: player.currentTrack?.id)
        .animation(.easeOut(duration: 0.2), value: keyboard.isVisible)
        .sheet(isPresented: $player.isShowingNowPlaying) {
            NowPlayingSheet()
                .presentationDragIndicator(.hidden)
        }
    }
}
