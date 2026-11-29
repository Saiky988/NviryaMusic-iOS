import SwiftUI

struct DiscoverView: View {
    @EnvironmentObject private var player: AudioPlayerManager

    @State private var quickNavs: [ExploreQuickNav] = []
    @State private var sections: [BrowseSection] = []
    @State private var isLoading: Bool = false
    @State private var errorMessage: String?
    @State private var navigationPath = NavigationPath()
    @State private var showAccountSheet: Bool = false
    @State private var showInlineNavTitle: Bool = false

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    HStack(alignment: .center) {
                        Text("Discover")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Color.primary)
                        Spacer()
                        AccountAvatarButton {
                            showAccountSheet = true
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .background(
                        GeometryReader { geo in
                            Color.clear
                                .onChange(of: geo.frame(in: .named("discoverScroll")).minY) { y in
                                    let shouldShow = y < -26
                                    if shouldShow != showInlineNavTitle {
                                        withAnimation(.easeInOut(duration: 0.16)) {
                                            showInlineNavTitle = shouldShow
                                        }
                                    }
                                }
                        }
                    )

                    if !quickNavs.isEmpty {
                        quickNavPills
                    }

                    if isLoading && sections.isEmpty {
                        discoverLoadingSkeleton
                    } else if let errorMessage, sections.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.system(size: 36, weight: .light))
                                .foregroundStyle(.secondary)
                            Text("Unable to load Discover")
                                .font(.headline)
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 32)
                            Button("Try Again") {
                                Task { await loadExplore(force: true) }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Brand.accent)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 64)
                    } else {
                        ForEach(Array(sections.enumerated()), id: \.element.id) { idx, section in
                            let displaySection: BrowseSection = {
                                // Promote the first album/playlist carousel to an editorial Featured Hero banner
                                if idx == 0 && section.layout == .carousel && !section.items.isEmpty {
                                    return BrowseSection(
                                        id: section.id,
                                        title: section.title,
                                        strapline: section.strapline,
                                        layout: .featuredHero,
                                        items: section.items,
                                        moodCategories: section.moodCategories,
                                        moreBrowseId: section.moreBrowseId,
                                        moreParams: section.moreParams
                                    )
                                }
                                return section
                            }()

                            BrowseSectionView(section: displaySection) { dest in
                                navigationPath.append(dest)
                            }
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, player.currentTrack != nil ? 86 : 24)
            }
            .coordinateSpace(name: "discoverScroll")
            .background(Color(uiColor: .systemBackground))
            .navigationTitle(showInlineNavTitle ? "Discover" : "")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showAccountSheet) {
                AccountView()
            }
            .navigationDestination(for: BrowseDestination.self) { dest in
                BrowseDestinationView(destination: dest)
            }
            .refreshable {
                await loadExplore(force: true)
            }
            .task {
                if sections.isEmpty {
                    await loadExplore(force: false)
                }
            }
        }
    }

    private var quickNavPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(quickNavs) { nav in
                    Button {
                        Haptics.light()
                        navigationPath.append(BrowseDestination.category(
                            browseId: nav.browseId,
                            params: nil,
                            title: nav.title
                        ))
                    } label: {
                        Text(nav.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 8)
                            .background(
                                Color(uiColor: .secondarySystemFill),
                                in: Capsule(style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var discoverLoadingSkeleton: some View {
        VStack(alignment: .leading, spacing: 26) {
            VStack(alignment: .leading, spacing: 12) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.primary.opacity(0.08))
                    .frame(width: 150, height: 22)
                    .padding(.horizontal, 20)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(0..<3, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.primary.opacity(0.07))
                                .frame(width: 280, height: 174)
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }

            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 12) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: 160, height: 22)
                        .padding(.horizontal, 20)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(0..<3, id: \.self) { _ in
                                VStack(alignment: .leading, spacing: 8) {
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(Color.primary.opacity(0.07))
                                        .frame(width: 154, height: 154)
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color.primary.opacity(0.06))
                                        .frame(width: 118, height: 13)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
            }
        }
        .redacted(reason: .placeholder)
    }

    private func loadExplore(force: Bool) async {
        guard !isLoading else { return }
        if !force && !sections.isEmpty { return }
        isLoading = true
        errorMessage = nil
        do {
            let feed = try await InnerTubeService.shared.fetchExploreFeed()
            quickNavs = feed.quickNavs
            sections = feed.sections
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
