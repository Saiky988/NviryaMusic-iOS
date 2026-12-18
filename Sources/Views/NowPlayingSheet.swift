import AVFoundation
import AVKit
import Combine
import MediaPlayer
import SwiftUI
import UIKit

/// Unified expanding/shrinking card that IS the MiniPlayerBar when collapsed and
/// physically expands into the full-screen NowPlayingSheet when opened (no card fade in/out).
/// Inside the card, a single HeroArtworkEntity smoothly scales and glides into position
/// with continuous corner rounding and smooth feather interpolation.
struct NowPlayingOverlayHost: View {
    private enum PanelMode: Equatable {
        case artwork
        case lyrics
        case queue
    }

    @EnvironmentObject private var player: AudioPlayerManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var downloads: DownloadManager
    @EnvironmentObject private var keyboard: KeyboardObserver
    @EnvironmentObject private var audioFX: AudioFXManager
    @EnvironmentObject private var theme: PlayerThemeStore

    private var hideWhenCollapsed: Bool {
        keyboard.isVisible && !player.isShowingNowPlaying
    }
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage("nvirya_artwork_style") private var artworkStyleRaw: String = ArtworkDisplayStyle.fullBleed.rawValue
    @AppStorage("nvirya_lyrics_highlight") private var lyricsHighlightRaw: String = LyricsHighlightMode.auto.rawValue
    @AppStorage("nvirya_beat_pulse") private var beatPulseEnabled: Bool = true
    @AppStorage("nvirya_lyrics_focus_scale") private var lyricsFocusScaleEnabled: Bool = true

    @State private var panelMode: PanelMode = .artwork
    @State private var ambientImage: UIImage?
    @State private var dismissDragOffset: CGFloat = 0
    @State private var miniDragOffset: CGFloat = 0
    @State private var horizontalSwipeOffset: CGFloat = 0
    @State private var lyricsControlsVisible: Bool = true
    @State private var hideControlsTask: Task<Void, Never>?
    @State private var starPopScale: CGFloat = 1.0
    @State private var showLyricsSyncPill: Bool = false
    @State private var showAudioFXSheet: Bool = false
    @State private var showPlayerStudioSheet: Bool = false
    @State private var showLyricsShareSheet: Bool = false
    @State private var exportItem: ExportItem?

    /// Tracks active drag via @GestureState so even if iOS cancels a drag mid-gesture,
    /// the card ALWAYS snaps cleanly back and can never get stuck halfway.
    @GestureState private var isSheetDragging: Bool = false

    private static var currentWindowSafeAreaInsets: UIEdgeInsets {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let keyWindow = scenes
            .flatMap(\.windows)
            .first(where: { $0.isKeyWindow }) ?? scenes.first?.windows.first
        return keyWindow?.safeAreaInsets ?? .zero
    }

    private var artworkStyle: ArtworkDisplayStyle {
        ArtworkDisplayStyle(rawValue: artworkStyleRaw) ?? .fullBleed
    }

    private var lyricsHighlightMode: LyricsHighlightMode {
        LyricsHighlightMode(rawValue: lyricsHighlightRaw) ?? .auto
    }

    private var showBottomControls: Bool {
        panelMode != .lyrics || lyricsControlsVisible
    }

    private var artworkCandidates: [URL] {
        if !player.currentArtworkCandidates.isEmpty {
            return player.currentArtworkCandidates
        }
        return player.currentTrack?.highResArtworkCandidates ?? []
    }

    var body: some View {
        GeometryReader { screenGeo in
            let W = screenGeo.size.width
            let H = screenGeo.size.height
            let windowInsets = Self.currentWindowSafeAreaInsets
            let safeTop = max(screenGeo.safeAreaInsets.top, windowInsets.top)
            let safeBottom = max(screenGeo.safeAreaInsets.bottom, windowInsets.bottom)
            let isOpen = player.isShowingNowPlaying

            let isLandscape = W > H
            let horizSafe = max(screenGeo.safeAreaInsets.leading, screenGeo.safeAreaInsets.trailing, windowInsets.left, windowInsets.right, 12)

            // MiniPlayer pill geometry (guaranteed 10pt clear gap above Mochy NavPill dock in Portrait & Landscape)
            let miniH: CGFloat = isLandscape ? 50 : 56
            let miniW: CGFloat = isLandscape ? min(max(280, W - horizSafe * 2 - 24), 480) : max(200, W - 24)
            let dockTopFromBottom: CGFloat = safeBottom + (isLandscape ? (8 + 46) : (10 + 56))
            let miniY: CGFloat = H - dockTopFromBottom - 10 - miniH + min(0, miniDragOffset * 0.35)
            let miniRect = CGRect(x: (W - miniW) * 0.5, y: miniY, width: miniW, height: miniH)

            // Morphing card frame: physically expands from MiniPlayer pill -> full-screen NowPlaying
            let expandedRect = CGRect(x: 0, y: max(0, dismissDragOffset), width: W, height: H)
            let cardRect = isOpen ? expandedRect : miniRect
            let cardCorner: CGFloat = isOpen ? (dismissDragOffset > 2 ? 38 : 0) : 18
            let usesCustomPlayerTheme = isOpen && theme.playerStyle != .flagship
            let usesVinylCover = isOpen && theme.playerStyle == .flagship && (isLandscape || (panelMode == .artwork && (theme.coverMode == .vinylDisc || theme.coverMode == .turntable)))
            let isFullBleedActive = isOpen && theme.playerStyle == .flagship && panelMode == .artwork && theme.coverMode == .fullBleed
            let artTarget: (rect: CGRect, corner: CGFloat) = {
                if !isOpen {
                    return (CGRect(x: 12, y: (miniH - 40) * 0.5, width: 40, height: 40), 8)
                }
                if panelMode == .artwork {
                    if theme.coverMode == .fullBleed {
                        let heroH = H * 0.62
                        let rect = CGRect(
                            x: horizontalSwipeOffset * 0.35,
                            y: 0,
                            width: W,
                            height: heroH
                        )
                        return (rect, dismissDragOffset > 2 ? 38 : 0)
                    } else {
                        let side = min(W - 48, max(210, H * 0.42), 340)
                        let scaledSide = player.isPlaying ? side : (side * 0.88)
                        let cardTop = max(safeTop, 44) + 52 + (side - scaledSide) * 0.5
                        let rect = CGRect(
                            x: (W - scaledSide) * 0.5 + horizontalSwipeOffset * 0.45,
                            y: cardTop,
                            width: scaledSide,
                            height: scaledSide
                        )
                        return (rect, 16)
                    }
                } else {
                    let headerTop = max(safeTop, 44) + 23
                    return (CGRect(x: 24, y: headerTop, width: 50, height: 50), 10)
                }
            }()

            if !hideWhenCollapsed || isOpen {
                ZStack(alignment: .topLeading) {
                    // Card Background: Liquid Glass pill when collapsed -> Ambient blurred backdrop when expanded
                    ZStack {
                        if !isOpen {
                            Rectangle()
                                .fill(NviryaPalette.surface.opacity(0.96))
                        } else if usesCustomPlayerTheme {
                            Color.black
                        }

                        flagshipBackdrop(isOpen: isOpen)
                            .opacity(isOpen && !usesCustomPlayerTheme ? 1 : 0)
                    }
                    .frame(width: cardRect.width, height: cardRect.height)

                    // Single Artwork Entity inside the morphing card (hidden for Vinyl/Turntable/iPod/Bedside)
                    if !usesCustomPlayerTheme && !usesVinylCover {
                        SingleHeroArtworkEntity(
                            candidates: artworkCandidates,
                            width: max(1, artTarget.rect.width),
                            height: max(1, artTarget.rect.height),
                            cornerRadius: artTarget.corner,
                            featherAmount: isFullBleedActive ? 1.0 : 0.0,
                            isPlaying: player.isPlaying,
                            isOpen: isOpen
                        )
                        .position(x: artTarget.rect.midX, y: artTarget.rect.midY)
                        .allowsHitTesting(false)
                    }

                    // Collapsed MiniPlayer Row (clean instant hide while expanding/collapsing so text never ghosts over artwork)
                    if let track = player.currentTrack, !isOpen {
                        miniPlayerRow(track: track)
                            .frame(width: miniW, height: miniH)
                            .transition(.opacity.animation(.easeOut(duration: 0.14)))
                    }

                    // Expanded NowPlaying Foreground Controls (strictly bounded to screen W x H so no theme can ever overflow)
                    if isOpen {
                        expandedThemeHost(W: W, H: H, safeTop: safeTop, safeBottom: safeBottom)
                            .frame(width: W, height: H)
                            .clipped()
                            .transition(.opacity)
                    }
                }
                .frame(width: cardRect.width, height: cardRect.height)
                .clipShape(RoundedRectangle(cornerRadius: cardCorner, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cardCorner, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.20),
                                    Color.white.opacity(0.05)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: isOpen ? 0 : 0.75
                        )
                        .allowsHitTesting(false)
                )
                .shadow(
                    color: Color.black.opacity(
                        isOpen
                            ? (dismissDragOffset > 2 ? 0.40 : 0.0)
                            : (systemColorScheme == .dark ? 0.36 : 0.14)
                    ),
                    radius: isOpen ? 22 : 16,
                    y: isOpen ? -4 : 6
                )
                .position(x: cardRect.midX, y: cardRect.midY)
                .animation(.spring(response: 0.38, dampingFraction: 0.90), value: isOpen)
                .animation(.spring(response: 0.40, dampingFraction: 0.84), value: panelMode)
                .animation(.spring(response: 0.42, dampingFraction: 0.84), value: artworkStyle)
                .animation(.spring(response: 0.46, dampingFraction: 0.82), value: player.isPlaying)
            }
        }
        .onChange(of: isSheetDragging) { dragging in
            if !dragging && dismissDragOffset > 0 && player.isShowingNowPlaying {
                if dismissDragOffset > 85 {
                    closeSheet()
                } else {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        dismissDragOffset = 0
                        horizontalSwipeOffset = 0
                    }
                }
            }
        }
        .onChange(of: player.isShowingNowPlaying) { showing in
            if showing {
                dismissDragOffset = 0
                miniDragOffset = 0
                horizontalSwipeOffset = 0
            } else {
                cancelLyricsAutoHide()
                dismissDragOffset = 0
                miniDragOffset = 0
                horizontalSwipeOffset = 0
            }
        }
        .onChange(of: panelMode) { newMode in
            if newMode == .lyrics {
                revealLyricsControls()
            } else {
                cancelLyricsAutoHide()
                withAnimation(.easeInOut(duration: 0.25)) {
                    lyricsControlsVisible = true
                }
            }
        }
        .onChange(of: player.isPlaying) { playing in
            if panelMode == .lyrics && player.isShowingNowPlaying {
                if playing {
                    scheduleLyricsControlsAutoHide()
                } else {
                    cancelLyricsAutoHide()
                    withAnimation(.easeInOut(duration: 0.3)) {
                        lyricsControlsVisible = true
                    }
                }
            }
        }
        .sheet(isPresented: $showAudioFXSheet) {
            AudioFXView()
        }
        .sheet(isPresented: $showPlayerStudioSheet) {
            PlayerStudioView()
        }
        .sheet(isPresented: $showLyricsShareSheet) {
            if let track = player.currentTrack, let lyrics = player.lyrics, !lyrics.lines.isEmpty {
                LyricsShareCardView(track: track, lines: lyrics.lines)
            }
        }
        .onDisappear {
            cancelLyricsAutoHide()
        }
        .task(id: artworkCandidates) {
            guard !artworkCandidates.isEmpty else {
                ambientImage = nil
                return
            }
            if let cached = ImageCache.shared.cachedBackdrop(for: artworkCandidates) {
                ambientImage = cached
                return
            }
            let loaded = await ImageCache.shared.loadAmbientBackdrop(from: artworkCandidates)
            withAnimation(.easeInOut(duration: 0.45)) {
                ambientImage = loaded
            }
        }
        .sheet(item: $exportItem) { item in
            ShareSheet(activityItems: [item.url])
        }
    }

    // MARK: - Collapsed MiniPlayer Row

    private func miniPlayerRow(track: Track) -> some View {
        HStack(spacing: 12) {
            // Left 40x40 slot filled by SingleHeroArtworkEntity
            Color.clear
                .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 1) {
                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                if !track.artist.isEmpty {
                    Text(track.artist)
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.62))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                player.togglePlayPause()
            } label: {
                Group {
                    if player.isBuffering {
                        ProgressView()
                            .tint(.white)
                            .controlSize(.small)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3)
                    }
                }
                .foregroundStyle(Color.white)
                .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)

            Button {
                player.nextTrack()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.body)
                    .foregroundStyle(Color.white.opacity(0.88))
                    .frame(width: 34, height: 36)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture {
            Haptics.light()
            withAnimation(.spring(response: 0.38, dampingFraction: 0.90)) {
                player.isShowingNowPlaying = true
            }
        }
        .gesture(
            DragGesture(minimumDistance: 14)
                .onChanged { value in
                    if value.translation.height < 0 {
                        miniDragOffset = value.translation.height
                    }
                }
                .onEnded { value in
                    if value.translation.height < -24 {
                        Haptics.light()
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.90)) {
                            miniDragOffset = 0
                            player.isShowingNowPlaying = true
                        }
                    } else {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            miniDragOffset = 0
                        }
                    }
                }
        )
    }

    // MARK: - Expanded Foreground Controls

    private func expandedForeground(W: CGFloat, H: CGFloat, safeTop: CGFloat, safeBottom: CGFloat) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.white.opacity(0.45))
                .frame(width: 38, height: 5)
                .padding(.top, max(safeTop, 44) + 6)
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .gesture(dismissDragGesture(screenHeight: H))

            if panelMode != .artwork {
                compactHeader
                    .padding(.horizontal, 24)
                    .padding(.top, 6)
                    .padding(.bottom, showLyricsSyncPill && panelMode == .lyrics ? 6 : 8)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if panelMode == .lyrics {
                            revealLyricsControls()
                        }
                    }
                    .gesture(dismissDragGesture(screenHeight: H))

                if panelMode == .lyrics && showLyricsSyncPill {
                    LyricsSyncOffsetPill(
                        lyricState: player.lyricState,
                        onNudge: { delta in
                            player.nudgeLyricsOffset(by: delta)
                            scheduleLyricsControlsAutoHide()
                        },
                        onReset: {
                            player.resetLyricsOffset()
                            scheduleLyricsControlsAutoHide()
                        }
                    )
                    .padding(.horizontal, 24)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }

            Group {
                switch panelMode {
                case .artwork:
                    artworkMetadataSpacer
                        .contentShape(Rectangle())
                        .gesture(artworkCombinedGesture(screenHeight: H))
                case .lyrics:
                    SyncedLyricsPanel(
                        lyricState: player.lyricState,
                        progress: player.progress,
                        lyrics: player.lyrics,
                        isLoading: player.isLoadingLyrics,
                        isPlaying: player.isPlaying,
                        controlsVisible: lyricsControlsVisible,
                        highlightMode: lyricsHighlightMode,
                        focusScaleEnabled: lyricsFocusScaleEnabled,
                        availableWidth: max(220, W - 52),
                        onSeek: { time in
                            player.seek(to: max(0, time - player.lyricState.lyricsOffset))
                            scheduleLyricsControlsAutoHide()
                        },
                        onUserInteraction: {
                            revealLyricsControls()
                        }
                    )
                case .queue:
                    queuePanel
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            if showBottomControls {
                VStack(spacing: 0) {
                    if let errorMessage = player.errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(Color.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Color.red.opacity(0.75), in: Capsule())
                            .padding(.horizontal, 24)
                            .padding(.bottom, 8)
                    }

                    playerScrubberView
                        .padding(.horizontal, 26)
                        .padding(.top, 6)



                    transportControls
                        .padding(.horizontal, 26)
                        .padding(.top, 18)

                    AppleMusicVolumeBar(onInteract: {
                        if panelMode == .lyrics {
                            scheduleLyricsControlsAutoHide()
                        }
                    })
                    .padding(.horizontal, 26)
                    .padding(.top, 20)

                    bottomBar
                        .padding(.horizontal, 36)
                        .padding(.top, 14)
                        .padding(.bottom, max(safeBottom, 24) + 6)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if panelMode == .lyrics {
                VStack(spacing: 6) {
                    Image(systemName: "chevron.compact.up")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.white.opacity(0.42))
                }
                .frame(maxWidth: .infinity)
                .frame(height: max(safeBottom + 36, 58))
                .contentShape(Rectangle())
                .onTapGesture {
                    Haptics.light()
                    revealLyricsControls()
                }
                .transition(.opacity)
            }
        }
    }

    private func closeSheet() {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.90)) {
            dismissDragOffset = 0
            horizontalSwipeOffset = 0
            player.isShowingNowPlaying = false
        }
    }

    // MARK: - Artwork Area Metadata Spacer

    @ViewBuilder
    private func flagshipBackdrop(isOpen: Bool) -> some View {
        switch theme.backgroundMode {
        case .ambientBlur:
            AmbientBackdropView(
                ambientImage: ambientImage,
                beatPulse: player.beatPulse,
                pulseEnabled: isOpen && beatPulseEnabled && !reduceMotion && player.isPlaying
            )
        case .coverGradient:
            ZStack {
                AmbientBackdropView(
                    ambientImage: ambientImage,
                    beatPulse: player.beatPulse,
                    pulseEnabled: false
                )
                LinearGradient(
                    colors: [Color.black.opacity(0.28), Color.black.opacity(0.68)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        case .darkGradient:
            Color(red: 0.10, green: 0.11, blue: 0.13)
        case .oledBlack:
            Color.black
        }
    }

    @ViewBuilder
    private func expandedThemeHost(W: CGFloat, H: CGFloat, safeTop: CGFloat, safeBottom: CGFloat) -> some View {
        switch theme.playerStyle {
        case .flagship:
            if W > H {
                flagshipLandscapeForeground(W: W, H: H, safeTop: safeTop, safeBottom: safeBottom)
                    .environment(\.colorScheme, .dark)
            } else {
                expandedForeground(W: W, H: H, safeTop: safeTop, safeBottom: safeBottom)
                    .environment(\.colorScheme, .dark)
            }
        case .poster:
            PosterPlayerView(
                progress: player.progress,
                onClose: { closeSheet() },
                onOpenStudio: { showPlayerStudioSheet = true },
                onOpenFX: { showAudioFXSheet = true }
            )
            .environment(\.colorScheme, .dark)
        case .timeline:
            TimelinePlayerView(
                progress: player.progress,
                onClose: { closeSheet() },
                onOpenStudio: { showPlayerStudioSheet = true },
                onOpenFX: { showAudioFXSheet = true }
            )
            .environment(\.colorScheme, .dark)
        case .lyricsFocus:
            LyricsFocusPlayerView(
                progress: player.progress,
                lyricState: player.lyricState,
                onClose: { closeSheet() },
                onOpenStudio: { showPlayerStudioSheet = true },
                onOpenShare: { showLyricsShareSheet = true }
            )
            .environment(\.colorScheme, .dark)
        case .ipod:
            IpodClassicPlayerView(
                progress: player.progress,
                onClose: { closeSheet() },
                onOpenStudio: { showPlayerStudioSheet = true },
                onOpenFX: { showAudioFXSheet = true }
            )
        case .bedside:
            BedsideClockPlayerView(
                progress: player.progress,
                onClose: { closeSheet() },
                onOpenStudio: { showPlayerStudioSheet = true }
            )
            .environment(\.colorScheme, .dark)
        case .bedsideTiles:
            BedsideTilesPlayerView(
                progress: player.progress,
                onClose: { closeSheet() },
                onOpenStudio: { showPlayerStudioSheet = true }
            )
            .environment(\.colorScheme, .dark)
        case .horizonDial:
            HorizonDialPlayerView(
                progress: player.progress,
                lyricState: player.lyricState,
                onClose: { closeSheet() },
                onOpenStudio: { showPlayerStudioSheet = true },
                onOpenShare: { showLyricsShareSheet = true }
            )
            .environment(\.colorScheme, .dark)
        case .turntable:
            TurntablePlayerView(
                progress: player.progress,
                onClose: { closeSheet() },
                onOpenStudio: { showPlayerStudioSheet = true },
                onOpenFX: { showAudioFXSheet = true }
            )
            .environment(\.colorScheme, .dark)
        }
    }

    private func flagshipLandscapeForeground(W: CGFloat, H: CGFloat, safeTop: CGFloat, safeBottom: CGFloat) -> some View {
        let artSide = min(H * 0.48, W * 0.25, 196)
        let showQueueRight = (panelMode == .queue)
        return VStack(spacing: 0) {
            HStack {
                Button {
                    Haptics.light()
                    closeSheet()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.white.opacity(0.85))
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.14), in: Circle())
                }
                .buttonStyle(.plain)

                Spacer()

                HStack(spacing: 10) {
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                            panelMode = showQueueRight ? .lyrics : .queue
                        }
                    } label: {
                        Image(systemName: showQueueRight ? "list.bullet.circle.fill" : "list.bullet")
                            .font(.subheadline)
                            .foregroundStyle(showQueueRight ? Brand.accent : Color.white.opacity(0.85))
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.14), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        Haptics.selection()
                        showAudioFXSheet = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.subheadline)
                            .foregroundStyle(audioFX.hasActiveEffects ? Brand.accent : Color.white.opacity(0.85))
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.14), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        Haptics.selection()
                        showPlayerStudioSheet = true
                    } label: {
                        Image(systemName: "paintpalette.fill")
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.85))
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.14), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, max(safeTop, 8))

            HStack(spacing: 24) {
                // Left Pane (Mochy Signature Landscape): Crisp Square Cover + Scrubber + Transport
                VStack(spacing: 12) {
                    Spacer(minLength: 0)

                    if theme.coverMode == .vinylDisc || theme.coverMode == .turntable {
                        TurntableVinylView(
                            candidates: artworkCandidates,
                            size: artSide,
                            isPlaying: player.isPlaying,
                            showTonearm: theme.coverMode == .turntable
                        )
                    } else {
                        ArtworkImageView(candidates: artworkCandidates, size: artSide, cornerRadius: 16)
                            .shadow(color: Color.black.opacity(0.45), radius: 18, y: 8)
                    }

                    if let track = player.currentTrack {
                        VStack(spacing: 2) {
                            Text(track.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Color.white)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.66))
                                .lineLimit(1)
                        }
                    }

                    playerScrubberView
                        .padding(.horizontal, 4)

                    HStack(spacing: 34) {
                        Button {
                            Haptics.light()
                            player.previousTrack()
                        } label: {
                            Image(systemName: "backward.fill")
                                .font(.title3)
                                .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.plain)

                        Button {
                            Haptics.medium()
                            player.togglePlayPause()
                        } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 32, weight: .bold))
                                .foregroundStyle(Color.white)
                                .frame(width: 46, height: 42)
                        }
                        .buttonStyle(.plain)

                        Button {
                            Haptics.light()
                            player.nextTrack()
                        } label: {
                            Image(systemName: "forward.fill")
                                .font(.title3)
                                .foregroundStyle(Color.white)
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer(minLength: 0)
                }
                .frame(width: min(W * 0.40, 340))

                // Right Pane: Kinetic Synced Lyrics by default (or Up Next Queue)
                Group {
                    if showQueueRight {
                        queuePanel
                    } else {
                        SyncedLyricsPanel(
                            lyricState: player.lyricState,
                            progress: player.progress,
                            lyrics: player.lyrics,
                            isLoading: player.isLoadingLyrics,
                            isPlaying: player.isPlaying,
                            controlsVisible: true,
                            highlightMode: lyricsHighlightMode,
                            focusScaleEnabled: lyricsFocusScaleEnabled,
                            availableWidth: max(220, W * 0.48),
                            onSeek: { time in
                                player.seek(to: max(0, time - player.lyricState.lyricsOffset))
                            },
                            onUserInteraction: {}
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
            .padding(.horizontal, 26)
            .padding(.bottom, max(safeBottom, 12))
        }
        .frame(width: W, height: H)
        .clipped()
    }

    @ViewBuilder
    private var playerScrubberView: some View {
        if theme.seekBarStyle == .classic {
            AppleMusicScrubber(
                progress: player.progress,
                onBeginScrub: {
                    player.beginScrubbing()
                    cancelLyricsAutoHide()
                },
                onEndScrub: { time in
                    player.endScrubbing(at: time)
                    if panelMode == .lyrics {
                        scheduleLyricsControlsAutoHide()
                    }
                }
            )
        } else {
            WavySeekBarView(
                progress: player.progress,
                style: theme.seekBarStyle,
                isPlaying: player.isPlaying,
                onSeek: { time in
                    player.seek(to: time)
                    if panelMode == .lyrics {
                        scheduleLyricsControlsAutoHide()
                    }
                }
            )
        }
    }

    private var artworkMetadataSpacer: some View {
        VStack(spacing: 0) {
            if theme.coverMode == .vinylDisc || theme.coverMode == .turntable {
                Spacer(minLength: 12)
                TurntableVinylView(
                    candidates: artworkCandidates,
                    size: 272,
                    isPlaying: player.isPlaying,
                    showTonearm: theme.coverMode == .turntable
                )
                .offset(x: horizontalSwipeOffset * 0.4)
                Spacer(minLength: 16)
            } else {
                Spacer(minLength: 20)
            }
            trackTitleRow
                .padding(.horizontal, 26)
                .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var trackTitleRow: some View {
        if let track = player.currentTrack {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title)
                        .font(.title3.bold())
                        .foregroundStyle(Color.white)
                        .lineLimit(1)

                    HStack(spacing: 7) {
                        Text(track.artist)
                            .font(.body)
                            .foregroundStyle(Color.white.opacity(0.72))
                            .lineLimit(1)

                        if let codec = player.audioCodecShortLabel {
                            Button {
                                Haptics.light()
                                showAudioFXSheet = true
                            } label: {
                                Text(codec)
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .tracking(0.4)
                                    .foregroundStyle(Color.white.opacity(audioFX.hasActiveEffects ? 1.0 : 0.85))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .strokeBorder(
                                                Color.white.opacity(audioFX.hasActiveEffects ? 0.95 : 0.65),
                                                lineWidth: 0.9
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                            .layoutPriority(1)
                            .accessibilityLabel("Audio quality \(codec), open Sound & Effects")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                trackActionButtons
            }
        }
    }

    // MARK: - Unstuck-Proof Global-Space Drag Gestures

    private func dismissDragGesture(screenHeight: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating($isSheetDragging) { _, state, _ in
                state = true
            }
            .onChanged { value in
                guard value.translation.height > 0,
                      abs(value.translation.height) > abs(value.translation.width) else { return }
                var t = Transaction()
                t.disablesAnimations = true
                withTransaction(t) {
                    dismissDragOffset = value.translation.height
                }
            }
            .onEnded { value in
                if value.translation.height > 85 || value.predictedEndTranslation.height > 180 {
                    Haptics.light()
                    closeSheet()
                } else {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        dismissDragOffset = 0
                    }
                }
            }
    }

    private func artworkCombinedGesture(screenHeight: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($isSheetDragging) { _, state, _ in
                state = true
            }
            .onChanged { value in
                var t = Transaction()
                t.disablesAnimations = true
                withTransaction(t) {
                    if abs(value.translation.height) >= abs(value.translation.width) {
                        if value.translation.height > 0 {
                            dismissDragOffset = value.translation.height
                        }
                    } else if dismissDragOffset == 0 {
                        horizontalSwipeOffset = value.translation.width
                    }
                }
            }
            .onEnded { value in
                if dismissDragOffset > 0 {
                    if value.translation.height > 85 || value.predictedEndTranslation.height > 180 {
                        Haptics.light()
                        closeSheet()
                    } else {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                            dismissDragOffset = 0
                        }
                    }
                } else if horizontalSwipeOffset != 0 {
                    if value.translation.width < -65 || value.predictedEndTranslation.width < -140 {
                        player.nextTrack()
                    } else if value.translation.width > 65 || value.predictedEndTranslation.width > 140 {
                        player.previousTrack()
                    }
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        horizontalSwipeOffset = 0
                    }
                }
            }
    }

    // MARK: - 5-Second Auto-Hide Controls in Lyrics Mode

    private func revealLyricsControls() {
        withAnimation(.easeInOut(duration: 0.32)) {
            lyricsControlsVisible = true
        }
        scheduleLyricsControlsAutoHide()
    }

    private func scheduleLyricsControlsAutoHide() {
        hideControlsTask?.cancel()
        guard panelMode == .lyrics && player.isPlaying && player.isShowingNowPlaying else { return }
        hideControlsTask = Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard panelMode == .lyrics && player.isPlaying && player.isShowingNowPlaying else { return }
                withAnimation(.easeInOut(duration: 0.45)) {
                    lyricsControlsVisible = false
                }
            }
        }
    }

    private func cancelLyricsAutoHide() {
        hideControlsTask?.cancel()
        hideControlsTask = nil
    }

    // MARK: - Compact Header (Lyrics & Queue Modes)

    private var compactHeader: some View {
        HStack(spacing: 12) {
            Color.clear
                .frame(width: 50, height: 50)

            VStack(alignment: .leading, spacing: 2) {
                Text(player.currentTrack?.title ?? "")
                    .font(.headline)
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                Text(player.currentTrack?.artist ?? "")
                    .font(.subheadline)
                    .foregroundStyle(Color.white.opacity(0.72))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if panelMode == .lyrics {
                LyricsSyncToggleButton(
                    lyricState: player.lyricState,
                    isExpanded: showLyricsSyncPill
                ) {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        showLyricsSyncPill.toggle()
                    }
                    revealLyricsControls()
                }
            }

            trackActionButtons
        }
    }

    @ViewBuilder
    private var trackActionButtons: some View {
        if let track = player.currentTrack {
            HStack(spacing: 10) {
                Button {
                    Haptics.medium()
                    library.toggleFavorite(track)
                    if !reduceMotion {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.45)) {
                            starPopScale = 1.3
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                starPopScale = 1.0
                            }
                        }
                    }
                } label: {
                    Image(systemName: library.isFavorite(track) ? "star.fill" : "star")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .scaleEffect(starPopScale)
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.16), in: Circle())
                }
                .buttonStyle(PressScaleButtonStyle())

                Menu {
                    Button {
                        Haptics.selection()
                        showPlayerStudioSheet = true
                    } label: {
                        Label("Player Themes & Lyrics", systemImage: "paintpalette")
                    }

                    if let lyrics = player.lyrics, !lyrics.lines.isEmpty {
                        Button {
                            Haptics.selection()
                            showLyricsShareSheet = true
                        } label: {
                            Label("Share Lyrics Card", systemImage: "quote.opening")
                        }
                    }

                    Button {
                        Haptics.selection()
                        theme.toggleSpeedDial(track)
                    } label: {
                        Label(
                            theme.isPinnedToSpeedDial(track) ? "Unpin from Speed Dial" : "Pin to Speed Dial",
                            systemImage: theme.isPinnedToSpeedDial(track) ? "pin.slash" : "pin"
                        )
                    }

                    Divider()

                    Menu {
                        ForEach(PlayerCoverMode.allCases) { style in
                            Button {
                                Haptics.selection()
                                withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                                    theme.coverMode = style
                                }
                            } label: {
                                HStack {
                                    Text(style.title)
                                    if theme.coverMode == style {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Label("Cover Style", systemImage: "opticaldisc")
                    }

                    Menu {
                        ForEach(LyricsHighlightMode.allCases) { mode in
                            Button {
                                Haptics.selection()
                                lyricsHighlightRaw = mode.rawValue
                            } label: {
                                HStack {
                                    Text(mode.label)
                                    if lyricsHighlightMode == mode {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Label("Lyrics Style", systemImage: "quote.bubble")
                    }

                    Button {
                        Haptics.selection()
                        beatPulseEnabled.toggle()
                    } label: {
                        Label(
                            beatPulseEnabled ? "Beat-Reactive Glow: On" : "Beat-Reactive Glow: Off",
                            systemImage: "waveform.path"
                        )
                    }

                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.80)) {
                            lyricsFocusScaleEnabled.toggle()
                        }
                    } label: {
                        Label(
                            lyricsFocusScaleEnabled ? "Lyrics Depth Focus: On" : "Lyrics Depth Focus: Off",
                            systemImage: "textformat.size"
                        )
                    }

                    Button {
                        Haptics.selection()
                        showAudioFXSheet = true
                    } label: {
                        Label(
                            audioFX.hasActiveEffects ? "Sound & Effects (Active)" : "Sound & Effects (EQ · 8D)",
                            systemImage: "slider.horizontal.3"
                        )
                    }

                    Divider()

                    Menu {
                        ForEach(AudioPlayerManager.supportedRates, id: \.self) { rate in
                            Button {
                                player.setPlaybackRate(rate)
                            } label: {
                                HStack {
                                    Text(String(format: "%.2gx", rate))
                                    if player.playbackRate == rate {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Label("Playback Speed", systemImage: "gauge.with.needle")
                    }

                    Menu {
                        ForEach(SleepTimerOption.presets) { option in
                            Button {
                                player.setSleepTimer(option)
                            } label: {
                                HStack {
                                    Text(option.label)
                                    if player.sleepTimerOption == option {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Label(
                            player.sleepTimerRemaining.map { "Sleep Timer (\(Track.formatTime($0)))" }
                                ?? (player.sleepTimerOption == .endOfTrack ? "Sleep Timer (End of Track)" : "Sleep Timer"),
                            systemImage: "moon.zzz"
                        )
                    }

                    if !library.playlists.isEmpty {
                        Menu {
                            ForEach(library.playlists) { playlist in
                                Button {
                                    Haptics.light()
                                    library.addTrack(track, toPlaylist: playlist.id)
                                } label: {
                                    Label(playlist.name, systemImage: "music.note.list")
                                }
                            }
                        } label: {
                            Label("Add to Playlist", systemImage: "plus.square.on.square")
                        }
                    }

                    Divider()

                    TrackDownloadMenuItems(track: track) { url in
                        exportItem = ExportItem(url: url)
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 32, height: 32)
                        .background(Color.white.opacity(0.16), in: Circle())
                }
            }
        }
    }

    // MARK: - Queue Panel

    private var queuePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                queueTogglePill(icon: "shuffle", isActive: player.shuffleEnabled) {
                    player.toggleShuffle()
                }
                queueTogglePill(icon: player.repeatMode.iconName, isActive: player.repeatMode != .off) {
                    player.cycleRepeatMode()
                }
                queueTogglePill(icon: "infinity", isActive: player.autoplayEnabled) {
                    player.toggleAutoplay()
                }
            }
            .padding(.horizontal, 24)

            HStack {
                Text("Playing Next")
                    .font(.headline)
                    .foregroundStyle(Color.white)
                Spacer()
                if !player.queue.isEmpty {
                    Button("Clear") {
                        Haptics.medium()
                        player.clearQueue()
                        closeSheet()
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 2)

            List {
                ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                    let isCurrent = index == player.currentIndex
                    Button {
                        player.playQueueIndex(index)
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkImageView(candidates: track.highResArtworkCandidates, size: 46, cornerRadius: 7)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.title)
                                    .font(.body.weight(isCurrent ? .semibold : .regular))
                                    .foregroundStyle(isCurrent ? Brand.accent : Color.white)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.subheadline)
                                    .foregroundStyle(Color.white.opacity(0.68))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Image(systemName: "line.3.horizontal")
                                .font(.subheadline)
                                .foregroundStyle(Color.white.opacity(0.38))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 6, leading: 24, bottom: 6, trailing: 24))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                .onDelete { offsets in
                    player.removeFromQueue(at: offsets)
                }
                .onMove { source, destination in
                    player.moveQueue(from: source, to: destination)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .black, location: 0.05),
                        .init(color: .black, location: 0.90),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func queueTogglePill(icon: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(isActive ? Color.black : Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(
                    isActive ? Color.white : Color.white.opacity(0.16),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    // MARK: - Transport Controls

    private var transportControls: some View {
        HStack(spacing: 48) {
            Button {
                player.previousTrack()
                if panelMode == .lyrics { scheduleLyricsControlsAutoHide() }
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 50, height: 50)
            }
            .buttonStyle(PressScaleButtonStyle())

            Button {
                player.togglePlayPause()
                if panelMode == .lyrics { scheduleLyricsControlsAutoHide() }
            } label: {
                Group {
                    if player.isBuffering {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(1.3)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 44, weight: .bold))
                            .foregroundStyle(Color.white)
                    }
                }
                .frame(width: 58, height: 58)
            }
            .buttonStyle(PressScaleButtonStyle())

            Button {
                player.nextTrack()
                if panelMode == .lyrics { scheduleLyricsControlsAutoHide() }
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 50, height: 50)
            }
            .buttonStyle(PressScaleButtonStyle())
        }
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        HStack {
            Button {
                Haptics.selection()
                withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                    panelMode = (panelMode == .lyrics) ? .artwork : .lyrics
                }
            } label: {
                Image(systemName: panelMode == .lyrics ? "quote.bubble.fill" : "quote.bubble")
                    .font(.title3)
                    .foregroundStyle(panelMode == .lyrics ? Color.black : Color.white.opacity(0.75))
                    .frame(width: 40, height: 34)
                    .background(
                        panelMode == .lyrics ? Color.white : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
            }
            .buttonStyle(PressScaleButtonStyle())

            Spacer()

            AirPlayRoutePicker()
                .frame(width: 36, height: 34)

            Spacer()

            Button {
                Haptics.selection()
                withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                    panelMode = (panelMode == .queue) ? .artwork : .queue
                }
            } label: {
                Image(systemName: "list.bullet")
                    .font(.title3)
                    .foregroundStyle(panelMode == .queue ? Color.black : Color.white.opacity(0.75))
                    .frame(width: 40, height: 34)
                    .background(
                        panelMode == .queue ? Color.white : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
            }
            .buttonStyle(PressScaleButtonStyle())
        }
    }
}

// MARK: - Single-Entity Morphing Artwork View (Continuous Corner Rounding & Feather)

private struct SingleHeroArtworkEntity: View {
    let candidates: [URL]
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat
    let featherAmount: Double
    let isPlaying: Bool
    let isOpen: Bool

    var body: some View {
        let f = min(max(featherAmount, 0), 1)
        // Continuous gradient mask: smoothly transitions between full-bleed bottom feather (f=1)
        // and solid rounded artwork (f=0) so switching to Lyrics/MiniPlayer never flashes a sharp cut.
        ArtworkImageView(candidates: candidates, size: nil, cornerRadius: 0)
            .frame(width: width, height: height)
            .scaleEffect(f > 0.5 && isPlaying ? 1.03 : 1.0)
            .frame(width: width, height: height)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.0),
                        .init(color: .black, location: 0.50),
                        .init(color: .black.opacity(1.0 - 0.16 * f), location: 0.62),
                        .init(color: .black.opacity(1.0 - 0.54 * f), location: 0.74),
                        .init(color: .black.opacity(1.0 - 0.86 * f), location: 0.86),
                        .init(color: .black.opacity(1.0 - 1.0 * f), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(
                color: Color.black.opacity(f > 0.5 ? 0 : (isOpen ? 0.34 : 0.16)),
                radius: f > 0.5 ? 0 : (isOpen ? 22 : 4),
                y: f > 0.5 ? 0 : (isOpen ? 10 : 2)
            )
    }
}

// MARK: - Beat-Reactive Ambient Backdrop

private struct AmbientBackdropView: View {
    let ambientImage: UIImage?
    @ObservedObject var beatPulse: BeatPulseStore
    let pulseEnabled: Bool

    var body: some View {
        let energy = pulseEnabled ? beatPulse.beatIntensity : 0.0
        GeometryReader { geo in
            ZStack {
                Color(red: 0.10, green: 0.10, blue: 0.12)

                if let ambientImage {
                    Image(uiImage: ambientImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(1.0 + CGFloat(energy) * 0.06)
                        .brightness(energy * 0.14)
                        .clipped()
                        .animation(.easeOut(duration: 0.14), value: energy)
                }

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.14),
                        Color.black.opacity(0.24),
                        Color.black.opacity(0.44)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }
}

// MARK: - Tactile Spring Button Style

private struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.84 : 1.0)
            .opacity(configuration.isPressed ? 0.82 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

// MARK: - Isolated Apple Music Capsule Scrubber

private struct AppleMusicScrubber: View {
    @ObservedObject var progress: PlaybackProgressStore
    let onBeginScrub: () -> Void
    let onEndScrub: (TimeInterval) -> Void

    @State private var isDragging: Bool = false
    @State private var dragProgress: Double = 0

    var body: some View {
        let total = max(progress.duration, 1)
        let current = isDragging ? dragProgress * total : progress.currentTime
        let ratio = min(max(current / total, 0), 1)

        VStack(spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.24))
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(isDragging ? 1.0 : 0.88))
                        .frame(width: max(0, geo.size.width * ratio))
                }
                .frame(height: isDragging ? 9 : 6)
                .frame(maxHeight: .infinity, alignment: .center)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !isDragging {
                                isDragging = true
                                onBeginScrub()
                            }
                            let pct = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                            dragProgress = pct
                        }
                        .onEnded { value in
                            let pct = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                            dragProgress = pct
                            isDragging = false
                            onEndScrub(pct * total)
                        }
                )
                .animation(.easeOut(duration: 0.16), value: isDragging)
            }
            .frame(height: 20)

            HStack {
                Text(Track.formatTime(current))
                Spacer()
                Text("-\(Track.formatTime(max(0, total - current)))")
            }
            .font(.caption2.monospacedDigit().weight(.medium))
            .foregroundStyle(Color.white.opacity(0.62))
        }
    }
}

// MARK: - Knobless Apple Music Capsule Volume Bar

private final class VolumeBridge: ObservableObject {
    @Published var volume: Double = Double(AVAudioSession.sharedInstance().outputVolume)
    private var observer: NSKeyValueObservation?
    weak var systemSlider: UISlider?

    init() {
        observer = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) { [weak self] _, change in
            guard let value = change.newValue else { return }
            DispatchQueue.main.async {
                self?.volume = Double(value)
            }
        }
    }

    func setVolume(_ value: Double) {
        let clamped = min(max(value, 0), 1)
        volume = clamped
        systemSlider?.setValue(Float(clamped), animated: false)
    }
}

private struct HiddenVolumeBridgeView: UIViewRepresentable {
    let bridge: VolumeBridge

    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 1, height: 1))
        view.alpha = 0.001
        if let slider = view.subviews.compactMap({ $0 as? UISlider }).first {
            bridge.systemSlider = slider
        }
        return view
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {
        if bridge.systemSlider == nil,
           let slider = uiView.subviews.compactMap({ $0 as? UISlider }).first {
            bridge.systemSlider = slider
        }
    }
}

private struct AppleMusicVolumeBar: View {
    let onInteract: () -> Void
    @StateObject private var bridge = VolumeBridge()
    @State private var isDragging: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "speaker.fill")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.62))

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.24))
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(isDragging ? 1.0 : 0.86))
                        .frame(width: max(0, geo.size.width * bridge.volume))
                }
                .frame(height: isDragging ? 9 : 6)
                .frame(maxHeight: .infinity, alignment: .center)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            isDragging = true
                            let pct = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                            bridge.setVolume(pct)
                            onInteract()
                        }
                        .onEnded { value in
                            let pct = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                            bridge.setVolume(pct)
                            isDragging = false
                            onInteract()
                        }
                )
                .animation(.easeOut(duration: 0.16), value: isDragging)
            }
            .frame(height: 22)

            Image(systemName: "speaker.wave.3.fill")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.62))
        }
        .background(HiddenVolumeBridgeView(bridge: bridge).frame(width: 1, height: 1))
    }
}

// MARK: - Liquid Water-Sweep Word-by-Word & Per-Visual-Line Cascading Spring Lyrics

private enum LyricRowLayout {
    static let fontSize: CGFloat = 28
    static let wordSpacing: CGFloat = 7
    private static let uiFont = UIFont.systemFont(ofSize: fontSize, weight: .bold)

    /// Measures exact rendered word widths against the available container width so a word
    /// NEVER splits mid-word across lines and every visual row has accurate cascading timing.
    static func visualRows(for text: String, maxWidth: CGFloat) -> [[String]] {
        let tokens = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard !tokens.isEmpty else { return [[text]] }
        let safeWidth = max(140, maxWidth - 10)
        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentWidth: CGFloat = 0

        for word in tokens {
            let wordWidth = ceil((word as NSString).size(withAttributes: [.font: uiFont]).width) + 2
            let needed = currentRow.isEmpty ? wordWidth : (currentWidth + wordSpacing + wordWidth)
            if currentRow.isEmpty || needed <= safeWidth {
                currentRow.append(word)
                currentWidth = needed
            } else {
                rows.append(currentRow)
                currentRow = [word]
                currentWidth = wordWidth
            }
        }
        if !currentRow.isEmpty {
            rows.append(currentRow)
        }
        return rows
    }
}

private struct PreparedLyricLine: Identifiable {
    let id: Int
    let line: LyricLine
    let rows: [[String]]
    let wordRanges: [(start: TimeInterval, end: TimeInterval)]

    static func build(lines: [LyricLine], duration: TimeInterval, availableWidth: CGFloat) -> [PreparedLyricLine] {
        lines.enumerated().map { index, line in
            let rows = LyricRowLayout.visualRows(for: line.text, maxWidth: availableWidth)
            let allWords = rows.flatMap { $0 }
            let nextTime: TimeInterval = (index + 1 < lines.count)
                ? lines[index + 1].time
                : max(duration, line.time + 4.0)
            let ranges = computeWordRanges(
                words: allWords,
                timedWords: line.words,
                lineStart: line.time,
                lineEnd: nextTime
            )
            return PreparedLyricLine(id: line.id, line: line, rows: rows, wordRanges: ranges)
        }
    }

    /// Computes even, character-weighted [start, end] time intervals once per song/width change
    /// instead of recalculating every 50ms.
    private static func computeWordRanges(
        words: [String],
        timedWords: [LyricWord]?,
        lineStart: TimeInterval,
        lineEnd: TimeInterval
    ) -> [(start: TimeInterval, end: TimeInterval)] {
        guard !words.isEmpty else { return [] }
        let rawSpan = max(0.55, lineEnd - lineStart)
        let completionLead = min(0.32, rawSpan * 0.14)
        let effectiveEnd = lineStart + max(0.35, rawSpan - completionLead)

        if let timed = timedWords, timed.count == words.count {
            return (0..<words.count).map { idx in
                let start = timed[idx].time
                let rawEnd: TimeInterval = (idx + 1 < timed.count) ? timed[idx + 1].time : effectiveEnd
                let end = max(start + 0.10, min(rawEnd, effectiveEnd))
                return (start, end)
            }
        }

        let weights = words.map { Double(max($0.count, 2)) + 1.4 }
        let totalWeight = max(1.0, weights.reduce(0, +))
        let sweepSpan = max(0.35, effectiveEnd - lineStart)

        var cursor = lineStart
        return weights.map { w in
            let dur = sweepSpan * (w / totalWeight)
            let start = cursor
            let end = cursor + max(0.08, dur)
            cursor = end
            return (start, end)
        }
    }
}

private struct SyncedLyricsPanel: View {
    @ObservedObject var lyricState: PlaybackActiveLineStore
    let progress: PlaybackProgressStore
    let lyrics: LyricsResult?
    let isLoading: Bool
    let isPlaying: Bool
    let controlsVisible: Bool
    let highlightMode: LyricsHighlightMode
    let focusScaleEnabled: Bool
    let availableWidth: CGFloat
    let onSeek: (TimeInterval) -> Void
    let onUserInteraction: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var preparedLines: [PreparedLyricLine] = []
    @State private var lastPreparedWidth: CGFloat = 0

    var body: some View {
        Group {
            if isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(.white)
                    Text("Loading Lyrics...")
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.7))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let lyrics, !lyrics.lines.isEmpty {
                let useWordSweep: Bool = {
                    switch highlightMode {
                    case .auto: return true
                    case .wordByWord: return true
                    case .lineByLine: return false
                    }
                }()
                let activeIdx = lyricState.activeLyricIndex

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 28) {
                            if lyrics.isSynced,
                               let firstTime = lyrics.lines.first?.time,
                               firstTime > 2.0,
                               activeIdx == nil {
                                IntroProgressDots(
                                    progress: progress,
                                    lyricsOffset: lyricState.lyricsOffset,
                                    firstLineTime: firstTime,
                                    isPlaying: isPlaying
                                )
                                .padding(.top, 14)
                                .id(-1)
                            }

                            ForEach(Array(preparedLines.enumerated()), id: \.element.id) { index, prepared in
                                let isActive = lyrics.isSynced && activeIdx == index
                                let isJustFinished = lyrics.isSynced && activeIdx == index + 1
                                let rawDistance = activeIdx.map { abs($0 - index) } ?? (index + 1)
                                let distanceTier = min(rawDistance, 4)

                                Button {
                                    if !controlsVisible {
                                        Haptics.light()
                                        onUserInteraction()
                                    } else {
                                        if lyrics.isSynced {
                                            Haptics.light()
                                            onSeek(prepared.line.time)
                                        }
                                        onUserInteraction()
                                    }
                                } label: {
                                    CascadingLyricBlock(
                                        prepared: prepared,
                                        progress: progress,
                                        lyricsOffset: lyricState.lyricsOffset,
                                        isSynced: lyrics.isSynced,
                                        isActive: isActive,
                                        isJustFinished: isJustFinished,
                                        distanceTier: distanceTier,
                                        useWordSweep: useWordSweep,
                                        focusScaleEnabled: focusScaleEnabled,
                                        reduceMotion: reduceMotion
                                    )
                                    .equatable()
                                }
                                .buttonStyle(.plain)
                                .id(index)
                            }

                            Text("Lyrics provided by \(lyrics.provider)")
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.4))
                                .padding(.top, 14)
                        }
                        .padding(.horizontal, 26)
                        .padding(.top, 26)
                        .padding(.bottom, controlsVisible ? 64 : 140)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 6).onChanged { _ in
                            onUserInteraction()
                        }
                    )
                    .simultaneousGesture(
                        TapGesture().onEnded {
                            if !controlsVisible {
                                onUserInteraction()
                            }
                        }
                    )
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .black, location: 0.08),
                                .init(color: .black, location: 0.85),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .onChange(of: lyricState.activeLyricIndex) { newIndex in
                        guard let newIndex else { return }
                        withAnimation(.spring(response: 0.86, dampingFraction: 0.78)) {
                            proxy.scrollTo(newIndex, anchor: UnitPoint(x: 0.5, y: 0.25))
                        }
                    }
                    .onAppear {
                        rebuildPreparedLinesIfNeeded(force: true)
                        if let current = lyricState.activeLyricIndex {
                            proxy.scrollTo(current, anchor: UnitPoint(x: 0.5, y: 0.25))
                        }
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "quote.bubble")
                        .font(.system(size: 36))
                        .foregroundStyle(Color.white.opacity(0.5))
                    Text("No Lyrics Available")
                        .font(.headline)
                        .foregroundStyle(Color.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture {
                    onUserInteraction()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: lyrics) { _ in
            rebuildPreparedLinesIfNeeded(force: true)
        }
        .onChange(of: availableWidth) { _ in
            rebuildPreparedLinesIfNeeded(force: false)
        }
    }

    private func rebuildPreparedLinesIfNeeded(force: Bool) {
        let roundedWidth = (availableWidth / 4).rounded() * 4
        if !force && abs(roundedWidth - lastPreparedWidth) < 4 && !preparedLines.isEmpty {
            return
        }
        lastPreparedWidth = roundedWidth
        guard let lyrics, !lyrics.lines.isEmpty else {
            preparedLines = []
            return
        }
        preparedLines = PreparedLyricLine.build(
            lines: lyrics.lines,
            duration: progress.duration,
            availableWidth: max(180, roundedWidth)
        )
    }
}

/// Renders each pre-measured visual row of a lyric stanza independently.
/// Only the single active line observes 20fps playback progress; all inactive rows stay static and GPU-cached.
private struct CascadingLyricBlock: View, Equatable {
    let prepared: PreparedLyricLine
    let progress: PlaybackProgressStore
    let lyricsOffset: TimeInterval
    let isSynced: Bool
    let isActive: Bool
    let isJustFinished: Bool
    let distanceTier: Int
    let useWordSweep: Bool
    let focusScaleEnabled: Bool
    let reduceMotion: Bool

    static func == (lhs: CascadingLyricBlock, rhs: CascadingLyricBlock) -> Bool {
        lhs.prepared.id == rhs.prepared.id
            && lhs.isSynced == rhs.isSynced
            && lhs.isActive == rhs.isActive
            && lhs.isJustFinished == rhs.isJustFinished
            && lhs.distanceTier == rhs.distanceTier
            && lhs.useWordSweep == rhs.useWordSweep
            && lhs.focusScaleEnabled == rhs.focusScaleEnabled
            && lhs.reduceMotion == rhs.reduceMotion
            && lhs.lyricsOffset == rhs.lyricsOffset
    }

    var body: some View {
        let baseOpacity: Double = {
            if !isSynced { return 0.88 }
            if isActive { return 1.0 }
            switch distanceTier {
            case 1: return 0.42
            case 2: return 0.28
            case 3: return 0.20
            default: return 0.14
            }
        }()
        let targetBlur: CGFloat = {
            if !isSynced || isActive || distanceTier <= 1 { return 0 }
            return distanceTier == 2 ? 0.9 : 1.5
        }()
        let targetScale: CGFloat = {
            if !isSynced { return 1.0 }
            if !focusScaleEnabled { return 1.0 }
            if isActive { return 1.02 }
            switch distanceTier {
            case 1: return 0.92
            case 2: return 0.86
            case 3: return 0.81
            default: return 0.77
            }
        }()

        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(prepared.rows.enumerated()), id: \.offset) { rowIdx, rowWords in
                let priorWords = prepared.rows.prefix(rowIdx).reduce(0) { $0 + $1.count }
                let rowText = rowWords.joined(separator: " ")

                // `.transition(.identity)` prevents SwiftUI from crossfading two overlapping text
                // layers during active-line swaps (completely eliminates double-vision ghosting).
                if isActive && isSynced && useWordSweep {
                    ActiveLiquidWordRow(
                        progress: progress,
                        lyricsOffset: lyricsOffset,
                        rowWords: rowWords,
                        priorWordIndex: priorWords,
                        wordRanges: prepared.wordRanges
                    )
                    .transition(.identity)
                } else if isJustFinished && isSynced && useWordSweep {
                    FadingOutLyricRow(
                        text: rowText,
                        targetOpacity: baseOpacity
                    )
                    .transition(.identity)
                } else {
                    Text(rowText)
                        .font(.system(size: LyricRowLayout.fontSize, weight: .bold))
                        .foregroundStyle(Color.white.opacity(baseOpacity))
                        .shadow(
                            color: isActive ? Color.white.opacity(0.24) : Color.clear,
                            radius: isActive ? 8 : 0
                        )
                        .transition(.identity)
                }
            }
        }
        .scaleEffect(targetScale, anchor: .leading)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.36), value: targetScale)
        .blur(radius: targetBlur)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Mounts at 1.0 (full bright white + glow) on Frame 0 when a Word-by-Word line finishes,
/// then glides smoothly to resting opacity over 0.52s with zero 1-frame snap and zero 20fps ticks.
private struct FadingOutLyricRow: View {
    let text: String
    let targetOpacity: Double
    @State private var highlight: Double = 1.0

    var body: some View {
        let opacity = targetOpacity + (1.0 - targetOpacity) * highlight
        Text(text)
            .font(.system(size: LyricRowLayout.fontSize, weight: .bold))
            .foregroundStyle(Color.white.opacity(opacity))
            .onAppear {
                withAnimation(.easeOut(duration: 0.52)) {
                    highlight = 0.0
                }
            }
    }
}

/// Isolated 20fps observer mounted ONLY on the currently active lyric line.
private struct ActiveLiquidWordRow: View {
    @ObservedObject var progress: PlaybackProgressStore
    let lyricsOffset: TimeInterval
    let rowWords: [String]
    let priorWordIndex: Int
    let wordRanges: [(start: TimeInterval, end: TimeInterval)]

    var body: some View {
        let now = progress.currentTime + lyricsOffset
        HStack(alignment: .firstTextBaseline, spacing: LyricRowLayout.wordSpacing) {
            ForEach(Array(rowWords.enumerated()), id: \.offset) { localIdx, word in
                let globalIdx = priorWordIndex + localIdx
                let wordProgress = progressForWord(at: globalIdx, now: now)
                LiquidWordToken(
                    word: word,
                    progress: wordProgress
                )
            }
        }
    }

    private func progressForWord(at globalIdx: Int, now: TimeInterval) -> Double {
        guard wordRanges.indices.contains(globalIdx) else { return 0.0 }
        let range = wordRanges[globalIdx]
        let span = max(0.08, range.end - range.start)
        return min(max((now - range.start) / span, 0), 1)
    }
}

/// Pure, silky horizontal liquid light sweep with zero per-word vertical subpixel jitter.
private struct LiquidWordToken: View {
    let word: String
    let progress: Double

    var body: some View {
        let p = min(max(progress, 0), 1)
        let softEdge = 0.26
        let trail = p * (1.0 + softEdge) - softEdge
        let lead = trail + softEdge

        Text(word)
            .font(.system(size: LyricRowLayout.fontSize, weight: .bold))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(Color.white.opacity(0.34))
            .overlay(
                Text(word)
                    .font(.system(size: LyricRowLayout.fontSize, weight: .bold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(Color.white)
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .white, location: 0.0),
                                .init(color: .white.opacity(0.55), location: 0.5),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: UnitPoint(x: trail, y: 0.5),
                            endPoint: UnitPoint(x: lead, y: 0.5)
                        )
                    )
            )
            .shadow(
                color: Color.white.opacity(0.22 * p),
                radius: 6 * p
            )
            .animation(.linear(duration: 0.05), value: p)
    }
}

/// Apple Music-style sequential 3-dot vocal countdown progress indicator:
/// each dot smoothly fades in and illuminates one-by-one (0-33%, 33-66%, 66-100%)
/// as the intro approaches the first lyric line.
private struct IntroProgressDots: View {
    @ObservedObject var progress: PlaybackProgressStore
    let lyricsOffset: TimeInterval
    let firstLineTime: TimeInterval
    let isPlaying: Bool

    var body: some View {
        let total = max(firstLineTime, 0.5)
        let elapsed = max(0, progress.currentTime + lyricsOffset)
        let overall = min(max(elapsed / total, 0), 1)

        HStack(spacing: 10) {
            ForEach(0..<3, id: \.self) { i in
                let segStart = Double(i) / 3.0
                let segEnd = Double(i + 1) / 3.0
                let fill = min(max((overall - segStart) / (segEnd - segStart), 0), 1)
                let dotOpacity = 0.22 + 0.78 * fill
                let dotScale = 0.86 + 0.22 * fill

                Circle()
                    .fill(Color.white.opacity(dotOpacity))
                    .frame(width: 12, height: 12)
                    .scaleEffect(dotScale)
                    .shadow(
                        color: Color.white.opacity(0.35 * fill),
                        radius: 6 * fill
                    )
                    .animation(.linear(duration: 0.08), value: fill)
            }
        }
        .opacity(isPlaying ? 1.0 : 0.6)
    }
}

// MARK: - Native AirPlay Route Picker

private struct AirPlayRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = UIColor.white.withAlphaComponent(0.75)
        picker.activeTintColor = UIColor.white
        picker.prioritizesVideoDevices = false
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

// MARK: - Lyrics Sync Offset Control

private struct LyricsSyncToggleButton: View {
    @ObservedObject var lyricState: PlaybackActiveLineStore
    let isExpanded: Bool
    let action: () -> Void

    private var isActive: Bool {
        isExpanded || abs(lyricState.lyricsOffset) >= 0.01
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: "timer")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isActive ? Color.black : Color.white)
                .frame(width: 32, height: 32)
                .background(
                    isActive ? Color.white : Color.white.opacity(0.16),
                    in: Circle()
                )
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}

private struct LyricsSyncOffsetPill: View {
    @ObservedObject var lyricState: PlaybackActiveLineStore
    let onNudge: (TimeInterval) -> Void
    let onReset: () -> Void

    private var formattedOffset: String {
        let val = lyricState.lyricsOffset
        if abs(val) < 0.01 { return "0.0s" }
        let sign = val > 0 ? "+" : ""
        return String(format: "%@%.2gs", sign, val)
    }

    var body: some View {
        HStack(spacing: 6) {
            syncButton("-0.5s") { onNudge(-0.5) }
            syncButton("-0.25s") { onNudge(-0.25) }

            Button(action: onReset) {
                Text(formattedOffset)
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(abs(lyricState.lyricsOffset) < 0.01 ? Color.white.opacity(0.82) : Color.white)
                    .frame(minWidth: 50)
                    .padding(.vertical, 6)
                    .background(
                        abs(lyricState.lyricsOffset) < 0.01 ? Color.white.opacity(0.10) : Brand.accent.opacity(0.85),
                        in: Capsule(style: .continuous)
                    )
            }
            .buttonStyle(PressScaleButtonStyle())

            syncButton("+0.25s") { onNudge(0.25) }
            syncButton("+0.5s") { onNudge(0.5) }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.white.opacity(0.20), lineWidth: 0.75)
        )
    }

    private func syncButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(Color.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.14), in: Capsule(style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}
