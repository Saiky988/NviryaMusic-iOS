import SwiftUI

enum NviryaTab: Int, CaseIterable, Identifiable {
    case home = 0
    case discover = 1
    case library = 2
    case search = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .discover: return "Discover"
        case .library: return "Library"
        case .search: return "Search"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .discover: return "safari.fill"
        case .library: return "music.note.list"
        case .search: return "magnifyingglass"
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var keyboard: KeyboardObserver
    @State private var selectedTab: NviryaTab = .home

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let safeBottom = geo.safeAreaInsets.bottom

            ZStack(alignment: .bottom) {
                NviryaPalette.canvas.ignoresSafeArea()

                // Active Tab Content (Preserves state across tab switches)
                ZStack {
                    HomeView()
                        .opacity(selectedTab == .home ? 1 : 0)
                        .allowsHitTesting(selectedTab == .home)

                    DiscoverView()
                        .opacity(selectedTab == .discover ? 1 : 0)
                        .allowsHitTesting(selectedTab == .discover)

                    LibraryView()
                        .opacity(selectedTab == .library ? 1 : 0)
                        .allowsHitTesting(selectedTab == .library)

                    SearchView()
                        .opacity(selectedTab == .search ? 1 : 0)
                        .allowsHitTesting(selectedTab == .search)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.colorScheme, .dark)

                // Mochy-style Floating Capsule Navigation Dock (hidden when NowPlaying is expanded or keyboard is up)
                if !player.isShowingNowPlaying && !keyboard.isVisible {
                    floatingDock(isLandscape: isLandscape)
                        .padding(.horizontal, isLandscape ? 24 : 18)
                        .padding(.bottom, max(safeBottom, isLandscape ? 8 : 10))
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                // Full-screen & MiniPlayer Overlay Host
                if player.currentTrack != nil {
                    NowPlayingOverlayHost()
                        .ignoresSafeArea()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea(.keyboard)
        .tint(Brand.accent)
        .animation(.spring(response: 0.36, dampingFraction: 0.88), value: player.isShowingNowPlaying)
        .animation(.spring(response: 0.30, dampingFraction: 0.86), value: selectedTab)
    }

    private func floatingDock(isLandscape: Bool) -> some View {
        HStack(spacing: isLandscape ? 8 : 6) {
            ForEach(NviryaTab.allCases) { tab in
                let active = selectedTab == tab
                Button {
                    Haptics.selection()
                    selectedTab = tab
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab.icon)
                            .font(.system(size: isLandscape ? 14 : 16, weight: .semibold))
                        if active || isLandscape {
                            Text(tab.title)
                                .font(.system(size: isLandscape ? 12 : 12.5, weight: .bold, design: .rounded))
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(active ? Color.white : Color.white.opacity(0.58))
                    .padding(.horizontal, active ? 16 : 12)
                    .frame(height: isLandscape ? 38 : 44)
                    .background(
                        active ? Brand.accent : Color.clear,
                        in: Capsule()
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(Color(red: 0.09, green: 0.10, blue: 0.14).opacity(0.92))
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )
        )
        .shadow(color: Color.black.opacity(0.45), radius: 18, y: 8)
    }
}
