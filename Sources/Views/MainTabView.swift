import SwiftUI

enum NviryaTab: Int, CaseIterable, Identifiable {
    case home = 0
    case search = 1
    case library = 2
    case discover = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .search: return "Search"
        case .library: return "Library"
        case .discover: return "Discover"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .library: return "music.note.list"
        case .discover: return "safari"
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var keyboard: KeyboardObserver
    @EnvironmentObject private var theme: PlayerThemeStore

    @State private var selectedTab: NviryaTab = .home
    @State private var showLaunchIntro: Bool = true
    @Namespace private var navPillNS

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let safeBottom = geo.safeAreaInsets.bottom

            ZStack(alignment: .bottom) {
                Color.black.ignoresSafeArea()

                // Active Tab Content (Preserves scroll & navigation state across tab switches)
                ZStack {
                    HomeView()
                        .opacity(selectedTab == .home ? 1 : 0)
                        .allowsHitTesting(selectedTab == .home)

                    SearchView()
                        .opacity(selectedTab == .search ? 1 : 0)
                        .allowsHitTesting(selectedTab == .search)

                    LibraryView()
                        .opacity(selectedTab == .library ? 1 : 0)
                        .allowsHitTesting(selectedTab == .library)

                    DiscoverView()
                        .opacity(selectedTab == .discover ? 1 : 0)
                        .allowsHitTesting(selectedTab == .discover)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.colorScheme, .dark)

                // Mochy NavPill Floating Monochrome Dock (exact #1C1C1E frosted pill + translucent highlight)
                if !player.isShowingNowPlaying && !keyboard.isVisible {
                    mochyNavPillBar(isLandscape: isLandscape)
                        .padding(.horizontal, isLandscape ? 28 : 22)
                        .padding(.bottom, isLandscape ? 8 : 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                // Full-screen & MiniPlayer Overlay Host (MiniPlayer sits strictly ABOVE the dock with 10pt gap)
                if player.currentTrack != nil {
                    NowPlayingOverlayHost()
                        .ignoresSafeArea()
                }

                // Mochy Launch Intro Overlay (plays once on cold start when enabled)
                if showLaunchIntro && theme.launchIntroEnabled {
                    LaunchIntroOverlay {
                        showLaunchIntro = false
                    }
                    .zIndex(999)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea(.keyboard)
        .tint(Color.white)
        .animation(.spring(response: 0.36, dampingFraction: 0.88), value: player.isShowingNowPlaying)
        .animation(.spring(response: 0.30, dampingFraction: 0.84), value: selectedTab)
    }

    private func mochyNavPillBar(isLandscape: Bool) -> some View {
        let barHeight: CGFloat = isLandscape ? 46 : 56
        let pillHeight: CGFloat = isLandscape ? 34 : 42

        return HStack(spacing: 4) {
            ForEach(NviryaTab.allCases) { tab in
                let active = selectedTab == tab
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.80)) {
                        selectedTab = tab
                    }
                } label: {
                    ZStack {
                        if active {
                            Capsule()
                                .fill(Color.white.opacity(0.15))
                                .matchedGeometryEffect(id: "mochy_nav_pill", in: navPillNS)
                        }

                        Image(systemName: tab.icon)
                            .font(.system(size: isLandscape ? 16 : 19, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? Color.white : Color.white.opacity(0.55))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: pillHeight)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: isLandscape ? 380 : 340)
        .frame(height: barHeight)
        .background(
            Capsule()
                .fill(NviryaPalette.surface.opacity(0.94))
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.75)
                )
        )
        .shadow(color: Color.black.opacity(0.55), radius: 20, y: 8)
    }
}
