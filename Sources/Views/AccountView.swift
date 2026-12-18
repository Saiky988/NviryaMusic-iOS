import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import PhotosUI
import SwiftUI

// MARK: - Studio Account Avatar Button

struct AccountAvatarButton: View {
    @EnvironmentObject private var account: AccountManager
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.light()
            action()
        } label: {
            if let user = account.currentUser {
                if let avatar = user.avatarURL, let url = URL(string: avatar) {
                    ArtworkImageView(candidates: [url], size: 32, cornerRadius: 16)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                        )
                } else {
                    Text(user.initials)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 32, height: 32)
                        .background(
                            LinearGradient(
                                colors: [Brand.accent, Color(red: 0.14, green: 0.24, blue: 0.62)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Circle()
                        )
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                }
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 28, weight: .regular))
                    .foregroundStyle(Color.white.opacity(0.88))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Settings")
    }
}

/// Retained for secondary detail views.
struct FloatingGlassHeaderBar: View {
    let title: String
    let isVisible: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(NviryaPalette.canvas.opacity(0.92), ignoresSafeAreaEdges: .top)
            Divider()
                .opacity(0.25)
        }
        .opacity(isVisible ? 1 : 0)
        .animation(.easeInOut(duration: 0.20), value: isVisible)
        .allowsHitTesting(false)
    }
}

// MARK: - Main Settings & Account Hub (Mochy Obsidian Studio Design)

private enum AccountRoute: Hashable {
    case signIn
    case createAccount
    case quickPair
    case approveDevice
    case editProfile
}

@MainActor
private final class AccountRouter: ObservableObject {
    @Published var path = NavigationPath()
}

struct AccountView: View {
    @EnvironmentObject private var account: AccountManager
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var audioFX: AudioFXManager
    @EnvironmentObject private var theme: PlayerThemeStore
    @EnvironmentObject private var stats: ListeningStatsStore
    @Environment(\.dismiss) private var dismiss

    @StateObject private var router = AccountRouter()
    @State private var searchText: String = ""
    @State private var selectedAvatarItem: PhotosPickerItem?
    @State private var showSignOutConfirm: Bool = false
    @State private var showAudioFXSheet: Bool = false
    @State private var showPlayerStudioSheet: Bool = false
    @State private var showRecapSheet: Bool = false
    @State private var statusBanner: String?

    private var appVersionText: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "5.4.8"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "67"
        return "v\(short) (\(build))"
    }

    private func matches(_ keywords: String) -> Bool {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return true }
        return keywords.lowercased().contains(q)
    }

    var body: some View {
        NavigationStack(path: $router.path) {
            ZStack {
                NviryaPalette.canvas.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        settingsTopBar
                        searchBar

                        if let err = account.errorMessage, !err.isEmpty {
                            feedbackBanner(text: err, isError: true)
                        }
                        if let banner = statusBanner {
                            feedbackBanner(text: banner, isError: false)
                        }

                        if matches("recommended horizon dial theme sound studio eq dsp quick") {
                            recommendedCard
                        }

                        if matches("player studio theme poster timeline horizon dial ipod bedside vinyl turntable seekbar") {
                            playerStudioBannerCard
                        }

                        if matches("account profile sign in login register nvirya id avatar cloud") {
                            if let user = account.currentUser, account.isSignedIn {
                                signedInProfileCard(user: user)
                            } else {
                                signedOutCard
                            }
                        }

                        if matches("audio sound studio eq reverb 8d loudness recap stats listening streak") {
                            audioAndRecapCard
                        }

                        if matches("playback fade speed dial pins studio") {
                            playbackCard
                        }

                        if account.isSignedIn && matches("cloud sync devices qr pair sessions revoke sign out") {
                            cloudAndDevicesCard
                        }

                        if matches("about version website github developer nvirya") {
                            aboutCard
                        }

                        if account.isSignedIn && matches("sign out logout") {
                            signOutButton
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 40)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(for: AccountRoute.self) { route in
                switch route {
                case .signIn:
                    AuthFormView(initialRegisterMode: false)
                case .createAccount:
                    AuthFormView(initialRegisterMode: true)
                case .quickPair:
                    QuickPairReceiveView()
                case .approveDevice:
                    ApproveDevicePairingView()
                case .editProfile:
                    EditProfileView()
                }
            }
            .sheet(isPresented: $showAudioFXSheet) {
                AudioFXView()
            }
            .sheet(isPresented: $showPlayerStudioSheet) {
                PlayerStudioView()
            }
            .sheet(isPresented: $showRecapSheet) {
                RecapStatsView()
            }
            .confirmationDialog(
                "Sign Out of Nvirya Cloud?",
                isPresented: $showSignOutConfirm,
                titleVisibility: .visible
            ) {
                Button("Sign Out", role: .destructive) {
                    Task {
                        await account.logout()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your local favorites, playlists, and listening history will remain on this iPhone.")
            }
            .onChange(of: selectedAvatarItem) { newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self) {
                        do {
                            try await account.uploadAvatar(imageData: data)
                            Haptics.light()
                            statusBanner = "Avatar updated."
                        } catch {
                            account.errorMessage = error.localizedDescription
                        }
                    }
                    selectedAvatarItem = nil
                }
            }
            .task {
                if account.isSignedIn {
                    await account.refreshProfileSilently()
                    await account.fetchSessions()
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .tint(Brand.accent)
    }

    // MARK: - Top Header & Search

    private var settingsTopBar: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Brand.accent.opacity(0.20))
                    .frame(width: 36, height: 36)
                Image(systemName: "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Brand.accent)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("Settings")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color.white)
                Text("Nvirya Studio · \(appVersionText)")
                    .font(.caption)
                    .foregroundStyle(NviryaPalette.inkMuted)
            }

            Spacer()

            Button {
                Haptics.light()
                dismiss()
            } label: {
                Text("Done")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(NviryaPalette.surfaceElevated, in: Capsule())
                    .overlay(Capsule().strokeBorder(NviryaPalette.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NviryaPalette.inkMuted)

            TextField("Search settings", text: $searchText)
                .font(.subheadline)
                .foregroundStyle(Color.white)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(NviryaPalette.inkMuted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(NviryaPalette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(NviryaPalette.stroke, lineWidth: 1)
        )
    }

    private func feedbackBanner(text: String, isError: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.subheadline)
            Text(text)
                .font(.footnote.weight(.medium))
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .foregroundStyle(isError ? Color.red : Color.green)
        .padding(14)
        .background((isError ? Color.red : Color.green).opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Mochy-Style Recommended For You Card

    private var recommendedCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("RECOMMENDED FOR YOU")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1.1)
                .foregroundStyle(NviryaPalette.inkMuted)

            HStack(spacing: 10) {
                Button {
                    Haptics.medium()
                    theme.playerStyle = .horizonDial
                    statusBanner = "Switched player theme to Horizon Dial."
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Image(systemName: "dial.medium.fill")
                            .font(.title3)
                            .foregroundStyle(Brand.accent)
                        Text("Horizon Dial")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.white)
                        Text("Curved arc + lyrics")
                            .font(.caption2)
                            .foregroundStyle(NviryaPalette.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(NviryaPalette.surfaceElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(theme.playerStyle == .horizonDial ? Brand.accent : NviryaPalette.stroke, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.light()
                    showAudioFXSheet = true
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.title3)
                            .foregroundStyle(Color.cyan)
                        Text("Sound Studio")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.white)
                        Text(audioFX.hasActiveEffects ? "DSP Active" : "10-Band EQ & 8D")
                            .font(.caption2)
                            .foregroundStyle(audioFX.hasActiveEffects ? Color.cyan : NviryaPalette.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(NviryaPalette.surfaceElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(NviryaPalette.stroke, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .nviryaCard(radius: 22)
    }

    // MARK: - Featured Player Studio Banner

    private var playerStudioBannerCard: some View {
        Button {
            Haptics.light()
            showPlayerStudioSheet = true
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Brand.accent, Color(red: 0.08, green: 0.14, blue: 0.36)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        Circle()
                            .fill(Color.white.opacity(0.10))
                            .frame(width: 150, height: 150)
                            .offset(x: 110, y: -34)
                    )
                    .clipped()

                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 50, height: 50)
                        Image(systemName: "paintpalette.fill")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Color.white)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Player Studio · 8 Themes")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Color.white)
                        Text("\(theme.playerStyle.title) · \(theme.coverMode.title) · \(theme.seekBarStyle.title)")
                            .font(.caption)
                            .foregroundStyle(Color.white.opacity(0.82))
                            .lineLimit(1)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.white.opacity(0.85))
                }
                .padding(18)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Nvirya ID Profile Cards

    private var signedOutCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Brand.accent.opacity(0.22))
                        .frame(width: 48, height: 48)
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Nvirya ID")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Color.white)
                    Text("Sync themes, library, listening recap & devices.")
                        .font(.caption)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
            }

            HStack(spacing: 10) {
                Button {
                    Haptics.light()
                    router.path.append(AccountRoute.signIn)
                } label: {
                    Text("Sign In")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Brand.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    Haptics.light()
                    router.path.append(AccountRoute.createAccount)
                } label: {
                    Text("Create Account")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(NviryaPalette.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(NviryaPalette.stroke, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }

            Button {
                Haptics.light()
                router.path.append(AccountRoute.quickPair)
            } label: {
                Label("Quick Pair with QR or Code", systemImage: "qrcode")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .nviryaCard(radius: 22)
    }

    private func signedInProfileCard(user: NviryaUser) -> some View {
        HStack(spacing: 14) {
            PhotosPicker(selection: $selectedAvatarItem, matching: .images, photoLibrary: .shared()) {
                ZStack(alignment: .bottomTrailing) {
                    if let avatar = user.avatarURL, let url = URL(string: avatar) {
                        ArtworkImageView(candidates: [url], size: 60, cornerRadius: 30)
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                    } else {
                        Text(user.initials)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 60, height: 60)
                            .background(Brand.accent, in: Circle())
                    }

                    Image(systemName: "camera.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 20, height: 20)
                        .background(Brand.accent, in: Circle())
                        .overlay(Circle().strokeBorder(NviryaPalette.surface, lineWidth: 1.5))
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                Text(user.displayName)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                Text("@\(user.username)")
                    .font(.subheadline)
                    .foregroundStyle(NviryaPalette.inkSecondary)
                    .lineLimit(1)
                Text("\(library.favorites.count) Favorites · \(library.playlists.count) Playlists")
                    .font(.caption2)
                    .foregroundStyle(NviryaPalette.inkMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                Haptics.light()
                router.path.append(AccountRoute.editProfile)
            } label: {
                Text("Edit")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Brand.accent.opacity(0.22), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .nviryaCard(radius: 22)
    }

    // MARK: - Studio Feature Cards

    private var audioFXSummaryText: String {
        var active: [String] = []
        if audioFX.eqEnabled { active.append("EQ") }
        if audioFX.loudnessEnabled { active.append("Loudness") }
        if audioFX.reverbEnabled { active.append("Reverb") }
        if audioFX.spatial8DEnabled { active.append("8D") }
        if audioFX.vibeMode != .normal { active.append(audioFX.vibeMode.title) }
        if abs(audioFX.stereoBalance) > 0.02 { active.append("Balance") }
        return active.isEmpty ? "EQ · Loudness · Reverb · 8D Audio" : active.joined(separator: " · ")
    }

    private var audioAndRecapCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("AUDIO & INSIGHTS")

            settingsRowButton(
                icon: "slider.horizontal.3",
                iconColor: Brand.accent,
                title: "Sound Studio",
                subtitle: audioFXSummaryText,
                subtitleAccent: audioFX.hasActiveEffects
            ) {
                showAudioFXSheet = true
            }

            Divider().overlay(NviryaPalette.stroke).padding(.leading, 54)

            settingsRowButton(
                icon: "chart.bar.xaxis",
                iconColor: Color.purple,
                title: "Listening Recap",
                subtitle: "Listener ID · Top Tracks · Listening Streak",
                subtitleAccent: false
            ) {
                showRecapSheet = true
            }
        }
        .nviryaCard(radius: 22)
    }

    private var playbackCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("PLAYBACK & STUDIO")

            HStack(spacing: 12) {
                iconBadge("waveform.path.ecg", color: Color.cyan)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Smooth Play/Pause Fade")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                    Text("Gentle volume ramp on transport controls")
                        .font(.caption)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
                Spacer()
                Toggle("", isOn: $theme.transportFadeEnabled)
                    .labelsHidden()
                    .tint(Brand.accent)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            Divider().overlay(NviryaPalette.stroke).padding(.leading, 54)

            HStack(spacing: 12) {
                iconBadge("pin.fill", color: Color.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Speed Dial Pins")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                    Text("Pinned directly to your Home Studio")
                        .font(.caption)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
                Spacer()
                Text("\(theme.speedDialTracks.count)/9")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(NviryaPalette.inkSecondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
        }
        .nviryaCard(radius: 22)
    }

    private var cloudAndDevicesCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("CLOUD & LINKED DEVICES")

            HStack(spacing: 12) {
                iconBadge("icloud.fill", color: Brand.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(syncStatusText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                    Text("Favorites, playlists, and saved albums")
                        .font(.caption)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
                Spacer()
                Button {
                    Haptics.light()
                    Task {
                        await account.syncNow()
                        if account.errorMessage == nil {
                            statusBanner = "Library synced."
                        }
                    }
                } label: {
                    if account.isSyncing {
                        ProgressView().tint(.white).controlSize(.small)
                    } else {
                        Text("Sync")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Brand.accent, in: Capsule())
                    }
                }
                .buttonStyle(.plain)
                .disabled(account.isSyncing)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            Divider().overlay(NviryaPalette.stroke).padding(.leading, 54)

            settingsRowButton(
                icon: "qrcode.viewfinder",
                iconColor: Color.green,
                title: "Link Another Device",
                subtitle: "Approve QR code or NVIR pairing code",
                subtitleAccent: false
            ) {
                router.path.append(AccountRoute.approveDevice)
            }

            ForEach(account.sessions) { item in
                Divider().overlay(NviryaPalette.stroke).padding(.leading, 54)
                HStack(spacing: 12) {
                    iconBadge(item.iconName, color: item.isCurrent ? Brand.accent : Color.gray)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(item.deviceName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.white)
                            if item.isCurrent {
                                Text("This Device")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Brand.accent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Brand.accent.opacity(0.18), in: Capsule())
                            }
                        }
                        Text("\(item.platform.uppercased()) · Active \(item.formattedLastActive)")
                            .font(.caption)
                            .foregroundStyle(NviryaPalette.inkSecondary)
                    }
                    Spacer()
                    if !item.isCurrent {
                        Button {
                            Haptics.medium()
                            Task { await account.revokeSession(tokenPrefix: item.tokenPrefix) }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.subheadline)
                                .foregroundStyle(Color.red.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
        .nviryaCard(radius: 22)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("ABOUT NVIRYA")

            aboutRow(label: "Version", value: appVersionText)
            Divider().overlay(NviryaPalette.stroke).padding(.leading, 16)

            if let websiteURL = URL(string: "https://nvirya.com") {
                Link(destination: websiteURL) {
                    aboutLinkRow(label: "Website", value: "nvirya.com")
                }
                Divider().overlay(NviryaPalette.stroke).padding(.leading, 16)
            }

            if let repoURL = URL(string: "https://github.com/Saiky988/NviryaMusic-iOS") {
                Link(destination: repoURL) {
                    aboutLinkRow(label: "Source Code", value: "Saiky988/NviryaMusic-iOS")
                }
                Divider().overlay(NviryaPalette.stroke).padding(.leading, 16)
            }

            aboutRow(label: "Developer", value: "Tuấn Khang (@Saiky988)")
        }
        .nviryaCard(radius: 22)
    }

    private var signOutButton: some View {
        Button {
            Haptics.medium()
            showSignOutConfirm = true
        } label: {
            Text("Sign Out")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.red)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.red.opacity(0.24), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .tracking(1.1)
            .foregroundStyle(NviryaPalette.inkMuted)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 6)
    }

    private func iconBadge(_ symbol: String, color: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(color.opacity(0.18))
                .frame(width: 34, height: 34)
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
        }
    }

    private func settingsRowButton(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        subtitleAccent: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            HStack(spacing: 12) {
                iconBadge(icon, color: iconColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(subtitleAccent ? Brand.accent : NviryaPalette.inkSecondary)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NviryaPalette.inkMuted)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func aboutRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Color.white)
            Spacer()
            Text(value)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(NviryaPalette.inkSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private func aboutLinkRow(label: String, value: String) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Color.white)
            Spacer()
            Text(value)
                .font(.subheadline)
                .foregroundStyle(NviryaPalette.inkSecondary)
                .lineLimit(1)
            Image(systemName: "arrow.up.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(NviryaPalette.inkMuted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private var syncStatusText: String {
        if account.isSyncing { return "Syncing library..." }
        guard let date = account.lastSyncDate else { return "Not synced yet" }
        if Date().timeIntervalSince(date) < 45 { return "Synced just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return "Synced \(formatter.localizedString(for: date, relativeTo: Date()))"
    }
}

// MARK: - Obsidian Dark Sign In / Create Account Screen

private struct AuthFormView: View {
    private enum Field: Hashable {
        case displayName
        case username
        case password
    }

    let initialRegisterMode: Bool

    @EnvironmentObject private var account: AccountManager
    @Environment(\.dismiss) private var dismiss

    @State private var isRegister: Bool = false
    @State private var displayName: String = ""
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var showPassword: Bool = false
    @State private var localError: String?
    @FocusState private var focusedField: Field?

    private var isUsernameValid: Bool {
        let cleaned = username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return cleaned.range(of: #"^[a-z0-9_.]{3,24}$"#, options: .regularExpression) != nil
    }

    private var canSubmit: Bool {
        if account.isBusy { return false }
        if isRegister {
            let trimmedDisplay = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            return !trimmedDisplay.isEmpty && trimmedDisplay.count <= 40 && isUsernameValid && password.count >= 6
        }
        return !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
    }

    var body: some View {
        ZStack {
            NviryaPalette.canvas.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    // Obsidian Studio Auth Hero
                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Brand.accent, Color(red: 0.06, green: 0.12, blue: 0.36)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                ZStack {
                                    Circle()
                                        .stroke(Color.white.opacity(0.14), lineWidth: 1.5)
                                        .frame(width: 210, height: 210)
                                        .offset(x: 110, y: -40)
                                    Circle()
                                        .fill(Color.white.opacity(0.08))
                                        .frame(width: 120, height: 120)
                                        .offset(x: -115, y: 50)
                                }
                            )
                            .clipped()
                            .shadow(color: Brand.accent.opacity(0.32), radius: 20, y: 10)

                        VStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(Color.white.opacity(0.18))
                                    .frame(width: 62, height: 62)
                                Image(systemName: isRegister ? "person.badge.plus" : "play.fill")
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundStyle(Color.white)
                            }

                            Text(isRegister ? "Create Nvirya ID" : "Welcome Back")
                                .font(.title2.weight(.heavy))
                                .foregroundStyle(Color.white)

                            Text(isRegister
                                 ? "One account for your themes, DSP, recap & playlists."
                                 : "Sign in to sync your themes, library & listening recap.")
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.84))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 18)
                        }
                        .padding(.vertical, 22)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                    // Obsidian Pill Mode Switcher
                    HStack(spacing: 6) {
                        modePill(title: "Sign In", active: !isRegister) {
                            isRegister = false
                        }
                        modePill(title: "Create Account", active: isRegister) {
                            isRegister = true
                        }
                    }
                    .padding(4)
                    .background(NviryaPalette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(NviryaPalette.stroke, lineWidth: 1))
                    .padding(.horizontal, 20)

                    // Obsidian Studio Input Fields
                    VStack(spacing: 12) {
                        if isRegister {
                            inputRow(icon: "person", focused: focusedField == .displayName) {
                                TextField("Display Name", text: $displayName)
                                    .foregroundStyle(Color.white)
                                    .textContentType(.name)
                                    .submitLabel(.next)
                                    .focused($focusedField, equals: .displayName)
                                    .onSubmit { focusedField = .username }
                            }
                        }

                        inputRow(icon: "at", focused: focusedField == .username) {
                            TextField("Username", text: $username)
                                .foregroundStyle(Color.white)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .textContentType(.username)
                                .submitLabel(.next)
                                .focused($focusedField, equals: .username)
                                .onSubmit { focusedField = .password }

                            if isRegister && !username.isEmpty {
                                Image(systemName: isUsernameValid ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(isUsernameValid ? Color.green : Color.orange)
                            }
                        }

                        inputRow(icon: "lock", focused: focusedField == .password) {
                            Group {
                                if showPassword {
                                    TextField("Password", text: $password)
                                        .foregroundStyle(Color.white)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                } else {
                                    SecureField("Password", text: $password)
                                        .foregroundStyle(Color.white)
                                }
                            }
                            .textContentType(isRegister ? .newPassword : .password)
                            .submitLabel(.go)
                            .focused($focusedField, equals: .password)
                            .onSubmit {
                                if canSubmit { submit() }
                            }

                            Button {
                                showPassword.toggle()
                            } label: {
                                Image(systemName: showPassword ? "eye.slash" : "eye")
                                    .font(.subheadline)
                                    .foregroundStyle(NviryaPalette.inkMuted)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)

                    if let localError {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.footnote)
                            Text(localError)
                                .font(.footnote.weight(.medium))
                                .multilineTextAlignment(.leading)
                        }
                        .foregroundStyle(Color.red)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(.horizontal, 20)
                    }

                    // Primary Action Button
                    VStack(spacing: 12) {
                        Button {
                            submit()
                        } label: {
                            HStack(spacing: 8) {
                                if account.isBusy {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Text(isRegister ? "Create Account" : "Sign In")
                                        .font(.headline.weight(.bold))
                                }
                            }
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(
                                canSubmit ? Brand.accent : Brand.accent.opacity(0.36),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(!canSubmit)

                        Text(isRegister
                             ? "No email required. Username uses 3-24 lowercase letters, numbers, underscores, or dots."
                             : "Keep a local backup if you forget your password.")
                            .font(.caption)
                            .foregroundStyle(NviryaPalette.inkMuted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 32)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isRegister ? "Create Account" : "Sign In")
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.colorScheme, .dark)
        .onAppear {
            isRegister = initialRegisterMode
        }
        .onChange(of: isRegister) { _ in
            localError = nil
        }
    }

    private func modePill(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                action()
            }
        } label: {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(active ? Color.white : NviryaPalette.inkSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(active ? Brand.accent : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func inputRow<Content: View>(icon: String, focused: Bool, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(focused ? Brand.accent : NviryaPalette.inkMuted)
                .frame(width: 20)

            content()
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(
            NviryaPalette.surface,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(focused ? Brand.accent : NviryaPalette.stroke, lineWidth: focused ? 1.4 : 1)
        )
    }

    private func submit() {
        focusedField = nil
        localError = nil
        Task {
            do {
                if isRegister {
                    try await account.register(username: username, displayName: displayName, password: password)
                } else {
                    try await account.login(username: username, password: password)
                }
                Haptics.light()
                dismiss()
            } catch {
                localError = error.localizedDescription
            }
        }
    }
}

// MARK: - Edit Profile & Change Password View

private struct EditProfileView: View {
    @EnvironmentObject private var account: AccountManager
    @Environment(\.dismiss) private var dismiss

    @State private var displayName: String = ""
    @State private var username: String = ""
    @State private var currentPassword: String = ""
    @State private var newPassword: String = ""
    @State private var localError: String?

    var body: some View {
        ZStack {
            NviryaPalette.canvas.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("PROFILE")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.1)
                            .foregroundStyle(NviryaPalette.inkMuted)

                        TextField("Display Name", text: $displayName)
                            .padding(14)
                            .background(NviryaPalette.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        TextField("Username", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(14)
                            .background(NviryaPalette.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .padding(16)
                    .nviryaCard(radius: 20)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("CHANGE PASSWORD (OPTIONAL)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.1)
                            .foregroundStyle(NviryaPalette.inkMuted)

                        SecureField("Current Password", text: $currentPassword)
                            .padding(14)
                            .background(NviryaPalette.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        SecureField("New Password (min 6 chars)", text: $newPassword)
                            .padding(14)
                            .background(NviryaPalette.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .padding(16)
                    .nviryaCard(radius: 20)

                    if let localError {
                        Text(localError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(18)
            }
        }
        .environment(\.colorScheme, .dark)
        .navigationTitle("Edit Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") {
                    saveChanges()
                }
                .font(.body.weight(.semibold))
                .foregroundStyle(Brand.accent)
                .disabled(account.isBusy || displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onAppear {
            displayName = account.currentUser?.displayName ?? ""
            username = account.currentUser?.username ?? ""
        }
    }

    private func saveChanges() {
        localError = nil
        Task {
            do {
                try await account.updateProfile(
                    displayName: displayName,
                    username: username,
                    currentPassword: newPassword.isEmpty ? nil : currentPassword,
                    newPassword: newPassword.isEmpty ? nil : newPassword
                )
                Haptics.light()
                dismiss()
            } catch {
                localError = error.localizedDescription
            }
        }
    }
}

// MARK: - Quick Pair Receive View (QR + NVIR-XXXX + Automatic Polling)

private struct QuickPairReceiveView: View {
    @EnvironmentObject private var account: AccountManager
    @Environment(\.dismiss) private var dismiss

    @State private var pairing: DevicePairingInitResponse?
    @State private var remainingSeconds: Int = 300
    @State private var errorText: String?
    @State private var pollTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 10)

            if let pairing {
                if let qrImage = generateQRCode(from: pairing.qrPayload) {
                    Image(uiImage: qrImage)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 210, height: 210)
                        .padding(16)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .shadow(color: Color.black.opacity(0.35), radius: 14, y: 6)
                }

                VStack(spacing: 6) {
                    Text(pairing.userCode)
                        .font(.system(size: 30, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.white)

                    Text("Scan this QR code or enter the code on a signed-in device.")
                        .font(.subheadline)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }

                HStack(spacing: 8) {
                    ProgressView()
                        .tint(.white)
                        .controlSize(.small)
                    Text("Waiting for approval · \(Track.formatTime(Double(max(remainingSeconds, 0))))")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(NviryaPalette.surface, in: Capsule())
            } else if let errorText {
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.largeTitle)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                    Text(errorText)
                        .font(.subheadline)
                        .foregroundStyle(NviryaPalette.inkSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                    Button("Try Again") {
                        startPairingFlow()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Brand.accent)
                }
            } else {
                ProgressView("Generating pairing code...")
                    .tint(.white)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(NviryaPalette.canvas.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .navigationTitle("Quick Pair")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { startPairingFlow() }
        .onDisappear { pollTask?.cancel() }
    }

    private func startPairingFlow() {
        pollTask?.cancel()
        errorText = nil
        pairing = nil

        pollTask = Task {
            do {
                let initResp = try await account.initDevicePairing()
                guard !Task.isCancelled else { return }
                pairing = initResp
                remainingSeconds = initResp.expiresIn
                let deadline = Date().addingTimeInterval(TimeInterval(initResp.expiresIn))

                while !Task.isCancelled {
                    let rem = Int(deadline.timeIntervalSinceNow)
                    remainingSeconds = max(0, rem)
                    if rem <= 0 {
                        errorText = "Pairing code expired. Tap Try Again to generate a new code."
                        pairing = nil
                        return
                    }
                    if let approved = try? await account.pollDevicePairing(secret: initResp.deviceSecret), approved {
                        Haptics.medium()
                        dismiss()
                        return
                    }
                    try? await Task.sleep(nanoseconds: 2_500_000_000)
                }
            } catch {
                guard !Task.isCancelled else { return }
                errorText = error.localizedDescription
            }
        }
    }

    private func generateQRCode(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImg)
    }
}

// MARK: - Approve Another Device View (Native QR Scanner + Manual Code)

private struct ApproveDevicePairingView: View {
    @EnvironmentObject private var account: AccountManager
    @Environment(\.dismiss) private var dismiss

    @State private var manualCode: String = ""
    @State private var pendingLookup: DevicePairingLookupResponse?
    @State private var showApproveAlert: Bool = false
    @State private var isProcessing: Bool = false
    @State private var feedbackMessage: String?
    @State private var errorText: String?

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                QRScannerCameraView { scanned in
                    handleScannedOrEnteredCode(scanned)
                }
                .frame(height: 270)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.75), lineWidth: 2)
                    .frame(width: 180, height: 180)
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            VStack(alignment: .leading, spacing: 10) {
                Text("Or Enter Pairing Code")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NviryaPalette.inkSecondary)

                HStack(spacing: 10) {
                    TextField("NVIR-XXXX", text: $manualCode)
                        .font(.body.monospaced())
                        .foregroundStyle(Color.white)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(NviryaPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(NviryaPalette.stroke, lineWidth: 1))

                    Button {
                        handleScannedOrEnteredCode(manualCode)
                    } label: {
                        if isProcessing {
                            ProgressView()
                                .tint(.white)
                                .frame(width: 86, height: 44)
                        } else {
                            Text("Continue")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.white)
                                .frame(width: 86, height: 44)
                                .background(Brand.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(isProcessing || manualCode.trimmingCharacters(in: .whitespacesAndNewlines).count < 4)
                }
            }
            .padding(.horizontal, 20)

            if let errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            if let feedbackMessage {
                Label(feedbackMessage, systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.green)
            }

            Spacer()
        }
        .background(NviryaPalette.canvas.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .navigationTitle("Link Device")
        .navigationBarTitleDisplayMode(.inline)
        .alert(
            "Approve Login?",
            isPresented: $showApproveAlert,
            presenting: pendingLookup
        ) { info in
            Button("Approve") {
                confirmApproval(code: info.userCode)
            }
            Button("Cancel", role: .cancel) {
                pendingLookup = nil
            }
        } message: { info in
            Text("Approve login for \(info.deviceName) (\(info.platform.uppercased()))?")
        }
    }

    private func handleScannedOrEnteredCode(_ raw: String) {
        guard !isProcessing, !showApproveAlert else { return }
        let code = AccountManager.extractPairCode(from: raw)
        guard code.count >= 4 else { return }

        isProcessing = true
        errorText = nil
        feedbackMessage = nil

        Task {
            do {
                let info = try await account.lookupDevicePairing(code: code)
                pendingLookup = info
                showApproveAlert = true
                Haptics.light()
            } catch {
                errorText = error.localizedDescription
            }
            isProcessing = false
        }
    }

    private func confirmApproval(code: String) {
        isProcessing = true
        errorText = nil
        Task {
            do {
                let name = try await account.approveDevicePairing(code: code)
                Haptics.medium()
                feedbackMessage = "Approved login for \(name)."
                manualCode = ""
                try? await Task.sleep(nanoseconds: 1_100_000_000)
                dismiss()
            } catch {
                errorText = error.localizedDescription
            }
            isProcessing = false
        }
    }
}

// MARK: - Native AVFoundation QR Code Scanner

private struct QRScannerCameraView: UIViewControllerRepresentable {
    let onCodeScanned: (String) -> Void

    func makeUIViewController(context: Context) -> QRScannerViewController {
        let vc = QRScannerViewController()
        vc.onCodeScanned = onCodeScanned
        return vc
    }

    func updateUIViewController(_ uiViewController: QRScannerViewController, context: Context) {}
}

private final class QRScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCodeScanned: ((String) -> Void)?

    private let captureSession = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var lastScanTime: Date = .distantPast

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configureCamera()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        let session = captureSession
        DispatchQueue.global(qos: .userInitiated).async {
            if !session.isRunning {
                session.startRunning()
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        let session = captureSession
        DispatchQueue.global(qos: .userInitiated).async {
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    private func configureCamera() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              captureSession.canAddInput(input) else {
            showFallbackLabel("Camera unavailable. Enter the pairing code below.")
            return
        }
        captureSession.addInput(input)

        let output = AVCaptureMetadataOutput()
        guard captureSession.canAddOutput(output) else { return }
        captureSession.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
        if output.availableMetadataObjectTypes.contains(.qr) {
            output.metadataObjectTypes = [.qr]
        }

        let preview = AVCaptureVideoPreviewLayer(session: captureSession)
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.bounds
        view.layer.addSublayer(preview)
        previewLayer = preview
    }

    private func showFallbackLabel(_ text: String) {
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard Date().timeIntervalSince(lastScanTime) > 1.8,
              let readable = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = readable.stringValue,
              !value.isEmpty else { return }
        lastScanTime = Date()
        onCodeScanned?(value)
    }
}
