import SwiftUI

struct MainTabView: View {
    @Binding var selectedThemeRaw: String
    @EnvironmentObject private var player: AudioPlayerManager
    @State private var selectedTab: Int = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                HomeView(selectedThemeRaw: $selectedThemeRaw)
                    .tabItem {
                        Label("Home", systemImage: "house.fill")
                    }
                    .tag(0)

                SearchView()
                    .tabItem {
                        Label("Search", systemImage: "magnifyingglass")
                    }
                    .tag(1)

                LibraryView(selectedThemeRaw: $selectedThemeRaw)
                    .tabItem {
                        Label("Library", systemImage: "music.note.list")
                    }
                    .tag(2)
            }

            if player.currentTrack != nil {
                MiniPlayerBar()
                    .padding(.bottom, 50)
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: player.currentTrack?.id)
        .sheet(isPresented: $player.isShowingNowPlaying) {
            NowPlayingSheet()
                .presentationDragIndicator(.visible)
        }
    }
}
