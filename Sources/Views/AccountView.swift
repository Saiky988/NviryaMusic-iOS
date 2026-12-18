import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import PhotosUI
import SwiftUI

// MARK: - Minimal Account Avatar Button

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
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                } else {
                    Text(user.initials)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 32, height: 32)
                        .background(NviryaPalette.iconCircle, in: Circle())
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
                .background(Color.black.opacity(0.92), ignoresSafeAreaEdges: .top)
            Divider()
                .opacity(0.25)
        }
        .opacity(isVisible ? 1 : 0)
        .animation(.easeInOut(duration: 0.20), value: isVisible)
        .allowsHitTesting(false)
    }
}

// MARK: - 1:1 MochySettingsScreen (Pure Black #000000 + #1C1C1E Bubbles + #333338 Monochrome Circles)

private enum AccountRoute: Hashable {
    case signIn
    case createAccount
    case quickPair
    case approveDevice
    case editProfile
    case appBehaviour
    case accountCloud
    case termsAndAbout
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
    @State private var showAudioFXSheet: Bool = false
    @State private var showPlayerStudioSheet: Bool = false
    @State private var showRecapSheet: Bool = false

    private func matches(_ keywords: String) -> Bool {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return true }
        return keywords.lowercased().contains(q)
    }

    var body: some View {
        NavigationStack(path: $router.path) {
            ZStack {
                Color.black.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        // Mochy Settings Top Header: Real NviryaMark + Bold 34pt "Settings" + Done
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 8) {
                                NviryaMarkView(size: 32)
                                Text("Settings")
                                    .font(.system(size: 34, weight: .bold))
                                    .foregroundStyle(Color.white)
                            }
                            Spacer()
                            Button {
                                Haptics.light()
                                dismiss()
                            } label: {
                                Text("Done")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.white)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(NviryaPalette.surface, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 4)
                        }
                        .padding(.bottom, 6)

                        // Mochy Search Field (#1C1C1E pill, zero outline)
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .font(.subheadline.weight(.medium))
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
                        .padding(.horizontal, 16)
                        .frame(height: 46)
                        .background(NviryaPalette.surface, in: Capsule())
                        .padding(.bottom, 8)

                        // Subtle divider (matching MochySettingsScreen.kt)
                        Rectangle()
                            .fill(Color.white.opacity(0.10))
                            .frame(height: 0.8)
                            .padding(.bottom, 6)

                        // Separate Mochy CategoryBubble Pills (#1C1C1E, #333338 monochrome circle + white icon)
                        if matches("audio lab eq equalizer loudness reverb 8d spatial dsp sound") {
                            mochyCategoryBubble(
                                title: "Audio Lab",
                                subtitle: audioFX.hasActiveEffects ? "DSP Active" : "EQ · Loudness · Reverb · 8D",
                                icon: "slider.horizontal.3"
                            ) {
                                showAudioFXSheet = true
                            }
                        }

                        if matches("now playing player theme style cover ring turntable poster timeline lyrics ipod bedside visualizer") {
                            mochyCategoryBubble(
                                title: "Now Playing",
                                subtitle: "\(theme.playerStyle.title) · \(theme.lyricsStyle.title)",
                                icon: "quote.bubble"
                            ) {
                                showPlayerStudioSheet = true
                            }
                        }

                        if matches("app behaviour behavior launch intro splash fade speed dial beat visualizer") {
                            mochyCategoryBubble(
                                title: "App Behaviour",
                                subtitle: "Launch intro · Playback fade · Speed Dial",
                                icon: "gearshape"
                            ) {
                                router.path.append(AccountRoute.appBehaviour)
                            }
                        }

                        if matches("listening recap stats history streak top tracks artists") {
                            mochyCategoryBubble(
                                title: "Listening Recap",
                                subtitle: "Listener ID · Top Tracks · Streak",
                                icon: "chart.bar"
                            ) {
                                showRecapSheet = true
                            }
                        }

                        if matches("account cloud sync nvirya id sign in login register profile devices qr pair") {
                            mochyCategoryBubble(
                                title: "Account & Cloud",
                                subtitle: account.isSignedIn ? "@\(account.currentUser?.username ?? "user")" : "Sign in · Sync · Pair devices",
                                icon: "person.crop.circle"
                            ) {
                                router.path.append(AccountRoute.accountCloud)
                            }
                        }

                        if matches("terms privacy policy about version github developer nvirya") {
                            mochyCategoryBubble(
                                title: "Terms & About",
                                subtitle: "Terms of Use · Privacy · v5.4.8",
                                icon: "doc.text"
                            ) {
                                router.path.append(AccountRoute.termsAndAbout)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 48)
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
                case .appBehaviour:
                    AppBehaviourSettingsView()
                case .accountCloud:
                    AccountCloudSettingsView(router: router)
                case .termsAndAbout:
                    TermsAndAboutView()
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
            .task {
                if account.isSignedIn {
                    await account.refreshProfileSilently()
                    await account.fetchSessions()
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .tint(Color.white)
    }

    private func mochyCategoryBubble(title: String, subtitle: String, icon: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            HStack(spacing: 13) {
                ZStack {
                    Circle()
                        .fill(NviryaPalette.iconCircle)
                        .frame(width: 40, height: 40)
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Color.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.white)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(NviryaPalette.inkMuted)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(NviryaPalette.inkMuted)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(NviryaPalette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - App Behaviour Settings Sub-Page

private struct AppBehaviourSettingsView: View {
    @EnvironmentObject private var theme: PlayerThemeStore

    var body: some View {
        List {
            Section {
                Toggle(isOn: $theme.launchIntroEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Launch Intro Animation")
                            .font(.subheadline.weight(.semibold))
                        Text("Animated Nvirya mark flight when opening the app")
                            .font(.caption)
                            .foregroundStyle(NviryaPalette.inkSecondary)
                    }
                }

                Toggle(isOn: $theme.beatVisualizerEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Cover Ring Beat Visualizer")
                            .font(.subheadline.weight(.semibold))
                        Text("Live reactive spectrum bars around the cover rim")
                            .font(.caption)
                            .foregroundStyle(NviryaPalette.inkSecondary)
                    }
                }

                Toggle(isOn: $theme.transportFadeEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Smooth Play / Pause Fade")
                            .font(.subheadline.weight(.semibold))
                        Text("Gentle volume ramp on transport controls")
                            .font(.caption)
                            .foregroundStyle(NviryaPalette.inkSecondary)
                    }
                }
            } header: {
                Text("Motion & Playback")
            }
            .listRowBackground(NviryaPalette.surface)

            Section {
                HStack {
                    Text("Speed Dial Pinned Tracks")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(theme.speedDialTracks.count)/9")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(NviryaPalette.inkSecondary)
                }
            } header: {
                Text("Home")
            }
            .listRowBackground(NviryaPalette.surface)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.black)
        .environment(\.colorScheme, .dark)
        .navigationTitle("App Behaviour")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Account & Cloud Sub-Page

private struct AccountCloudSettingsView: View {
    @EnvironmentObject private var account: AccountManager
    @EnvironmentObject private var library: LibraryStore
    @ObservedObject var router: AccountRouter

    @State private var selectedAvatarItem: PhotosPickerItem?
    @State private var showSignOutConfirm: Bool = false
    @State private var statusBanner: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    if let err = account.errorMessage, !err.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                            Text(err)
                                .font(.footnote)
                            Spacer()
                        }
                        .foregroundStyle(Color.red)
                        .padding(14)
                        .background(Color.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if let banner = statusBanner {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                            Text(banner)
                                .font(.footnote)
                            Spacer()
                        }
                        .foregroundStyle(Color.green)
                        .padding(14)
                        .background(Color.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if let user = account.currentUser, account.isSignedIn {
                        // Signed-in Profile Bubble
                        HStack(spacing: 14) {
                            PhotosPicker(selection: $selectedAvatarItem, matching: .images, photoLibrary: .shared()) {
                                ZStack(alignment: .bottomTrailing) {
                                    if let avatar = user.avatarURL, let url = URL(string: avatar) {
                                        ArtworkImageView(candidates: [url], size: 58, cornerRadius: 29)
                                    } else {
                                        Text(user.initials)
                                            .font(.title3.weight(.bold))
                                            .foregroundStyle(Color.white)
                                            .frame(width: 58, height: 58)
                                            .background(NviryaPalette.iconCircle, in: Circle())
                                    }
                                    Image(systemName: "camera.fill")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(Color.black)
                                        .frame(width: 20, height: 20)
                                        .background(Color.white, in: Circle())
                                }
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(user.displayName)
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(Color.white)
                                Text("@\(user.username)")
                                    .font(.subheadline)
                                    .foregroundStyle(NviryaPalette.inkSecondary)
                                Text("\(library.favorites.count) Favorites · \(library.playlists.count) Playlists")
                                    .font(.caption2)
                                    .foregroundStyle(NviryaPalette.inkMuted)
                            }
                            Spacer()
                            Button("Edit") {
                                router.path.append(AccountRoute.editProfile)
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Color.white, in: Capsule())
                        }
                        .padding(16)
                        .nviryaCard(radius: 20)

                        // Sync Bubble
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(account.isSyncing ? "Syncing..." : "Cloud Sync")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.white)
                                Text("Favorites, playlists, and saved albums")
                                    .font(.caption)
                                    .foregroundStyle(NviryaPalette.inkMuted)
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
                                Text("Sync Now")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color.black)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(Color.white, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(account.isSyncing)
                        }
                        .padding(16)
                        .nviryaCard(radius: 20)

                        // Link Device & Active Sessions
                        VStack(alignment: .leading, spacing: 12) {
                            Button {
                                router.path.append(AccountRoute.approveDevice)
                            } label: {
                                HStack {
                                    Label("Link Another Device (QR / Code)", systemImage: "qrcode.viewfinder")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Color.white)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(NviryaPalette.inkMuted)
                                }
                            }
                            .buttonStyle(.plain)

                            ForEach(account.sessions) { item in
                                Divider().overlay(Color.white.opacity(0.08))
                                HStack(spacing: 12) {
                                    Image(systemName: item.iconName)
                                        .foregroundStyle(Color.white)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.isCurrent ? "\(item.deviceName) (This Device)" : item.deviceName)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(Color.white)
                                        Text("\(item.platform.uppercased()) · Active \(item.formattedLastActive)")
                                            .font(.caption)
                                            .foregroundStyle(NviryaPalette.inkMuted)
                                    }
                                    Spacer()
                                    if !item.isCurrent {
                                        Button {
                                            Task { await account.revokeSession(tokenPrefix: item.tokenPrefix) }
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(Color.red)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .nviryaCard(radius: 20)

                        Button {
                            showSignOutConfirm = true
                        } label: {
                            Text("Sign Out")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Color.red)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(NviryaPalette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    } else {
                        // Signed-out Monochrome Card
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 12) {
                                NviryaMarkView(size: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Nvirya Account")
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(Color.white)
                                    Text("Sync library, themes, recap & paired devices.")
                                        .font(.caption)
                                        .foregroundStyle(NviryaPalette.inkSecondary)
                                }
                            }

                            HStack(spacing: 10) {
                                Button {
                                    router.path.append(AccountRoute.signIn)
                                } label: {
                                    Text("Sign In")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(Color.black)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 46)
                                        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    router.path.append(AccountRoute.createAccount)
                                } label: {
                                    Text("Create Account")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Color.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 46)
                                        .background(NviryaPalette.iconCircle, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                router.path.append(AccountRoute.quickPair)
                            } label: {
                                Label("Quick Pair with QR or Code", systemImage: "qrcode")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.white.opacity(0.88))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(18)
                        .nviryaCard(radius: 22)
                    }
                }
                .padding(20)
            }
        }
        .environment(\.colorScheme, .dark)
        .navigationTitle("Account & Cloud")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Sign Out of Nvirya Cloud?", isPresented: $showSignOutConfirm, titleVisibility: .visible) {
            Button("Sign Out", role: .destructive) {
                Task { await account.logout() }
            }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: selectedAvatarItem) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    do {
                        try await account.uploadAvatar(imageData: data)
                        statusBanner = "Avatar updated."
                    } catch {
                        account.errorMessage = error.localizedDescription
                    }
                }
                selectedAvatarItem = nil
            }
        }
    }
}

// MARK: - Terms of Use, Privacy Policy & About Sub-Page

private struct TermsAndAboutView: View {
    private var appVersionText: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "5.4.8"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "68"
        return "v\(short) (\(build))"
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        NviryaMarkView(size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Nvirya Music")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(Color.white)
                            Text("\(appVersionText) · Built by Tuấn Khang (@Saiky988)")
                                .font(.caption)
                                .foregroundStyle(NviryaPalette.inkSecondary)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nviryaCard(radius: 20)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Terms of Use")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Color.white)

                        Text("Nvirya Music is an independent, local-first audio player client. Playback streams and metadata are retrieved directly from public media endpoints on demand. You are responsible for complying with applicable copyright laws and third-party terms in your jurisdiction.")
                            .font(.subheadline)
                            .foregroundStyle(NviryaPalette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nviryaCard(radius: 20)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Privacy & Local Data")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Color.white)

                        Text("Favorites, playlists, DSP settings, themes, and listening statistics are stored locally on your iPhone. Cloud sync via api.nvirya.com is optional and only stores encrypted session tokens, your chosen username, and library snapshots you explicitly sync. No third-party analytics or ad trackers are bundled.")
                            .font(.subheadline)
                            .foregroundStyle(NviryaPalette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nviryaCard(radius: 20)

                    VStack(spacing: 0) {
                        if let websiteURL = URL(string: "https://nvirya.com") {
                            Link(destination: websiteURL) {
                                HStack {
                                    Text("Website")
                                        .foregroundStyle(Color.white)
                                    Spacer()
                                    Text("nvirya.com")
                                        .foregroundStyle(NviryaPalette.inkSecondary)
                                    Image(systemName: "arrow.up.right")
                                        .font(.caption)
                                        .foregroundStyle(NviryaPalette.inkMuted)
                                }
                                .padding(16)
                            }
                            Divider().overlay(Color.white.opacity(0.08))
                        }

                        if let repoURL = URL(string: "https://github.com/Saiky988/NviryaMusic-iOS") {
                            Link(destination: repoURL) {
                                HStack {
                                    Text("Source Code")
                                        .foregroundStyle(Color.white)
                                    Spacer()
                                    Text("Saiky988/NviryaMusic-iOS")
                                        .foregroundStyle(NviryaPalette.inkSecondary)
                                        .lineLimit(1)
                                    Image(systemName: "arrow.up.right")
                                        .font(.caption)
                                        .foregroundStyle(NviryaPalette.inkMuted)
                                }
                                .padding(16)
                            }
                        }
                    }
                    .nviryaCard(radius: 20)
                }
                .padding(20)
            }
        }
        .environment(\.colorScheme, .dark)
        .navigationTitle("Terms & About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Monochrome Sign In / Create Account Screen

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
            Color.black.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    VStack(spacing: 12) {
                        NviryaMarkView(size: 54)
                        Text(isRegister ? "Create Account" : "Sign In")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Color.white)
                        Text(isRegister
                             ? "Sync your library, themes, recap & paired devices."
                             : "Sign in with your Nvirya username and password.")
                            .font(.caption)
                            .foregroundStyle(NviryaPalette.inkSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 18)

                    HStack(spacing: 6) {
                        modePill(title: "Sign In", active: !isRegister) { isRegister = false }
                        modePill(title: "Create Account", active: isRegister) { isRegister = true }
                    }
                    .padding(4)
                    .background(NviryaPalette.surface, in: Capsule())
                    .padding(.horizontal, 20)

                    VStack(spacing: 12) {
                        if isRegister {
                            inputRow(icon: "person") {
                                TextField("Display Name", text: $displayName)
                                    .foregroundStyle(Color.white)
                                    .textContentType(.name)
                                    .submitLabel(.next)
                                    .focused($focusedField, equals: .displayName)
                                    .onSubmit { focusedField = .username }
                            }
                        }

                        inputRow(icon: "at") {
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

                        inputRow(icon: "lock") {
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
                        .background(Color.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .padding(.horizontal, 20)
                    }

                    VStack(spacing: 12) {
                        Button {
                            submit()
                        } label: {
                            HStack(spacing: 8) {
                                if account.isBusy {
                                    ProgressView()
                                        .tint(.black)
                                } else {
                                    Text(isRegister ? "Create Account" : "Sign In")
                                        .font(.headline.weight(.bold))
                                }
                            }
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(
                                canSubmit ? Color.white : Color.white.opacity(0.32),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(!canSubmit)

                        Text(isRegister
                             ? "Username uses 3-24 lowercase letters, numbers, underscores, or dots."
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
        .onAppear { isRegister = initialRegisterMode }
        .onChange(of: isRegister) { _ in localError = nil }
    }

    private func modePill(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) { action() }
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(active ? Color.black : NviryaPalette.inkSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(active ? Color.white : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func inputRow<Content: View>(icon: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(NviryaPalette.inkMuted)
                .frame(width: 20)
            content()
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(NviryaPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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

// MARK: - Edit Profile View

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
            Color.black.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Profile")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.white)
                        TextField("Display Name", text: $displayName)
                            .padding(14)
                            .background(NviryaPalette.iconCircle, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        TextField("Username", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(14)
                            .background(NviryaPalette.iconCircle, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .padding(16)
                    .nviryaCard(radius: 20)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Change Password (Optional)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.white)
                        SecureField("Current Password", text: $currentPassword)
                            .padding(14)
                            .background(NviryaPalette.iconCircle, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        SecureField("New Password (min 6 chars)", text: $newPassword)
                            .padding(14)
                            .background(NviryaPalette.iconCircle, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .padding(16)
                    .nviryaCard(radius: 20)

                    if let localError {
                        Text(localError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
                .padding(20)
            }
        }
        .environment(\.colorScheme, .dark)
        .navigationTitle("Edit Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") { saveChanges() }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.white)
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

// MARK: - Quick Pair Receive View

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
                    ProgressView().tint(.white).controlSize(.small)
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
                    Button("Try Again") { startPairingFlow() }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.white)
                        .foregroundStyle(Color.black)
                }
            } else {
                ProgressView("Generating pairing code...")
                    .tint(.white)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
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
                        errorText = "Pairing code expired. Tap Try Again."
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

// MARK: - Approve Another Device View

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

                    Button {
                        handleScannedOrEnteredCode(manualCode)
                    } label: {
                        if isProcessing {
                            ProgressView().tint(.black).frame(width: 86, height: 44)
                        } else {
                            Text("Continue")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.black)
                                .frame(width: 86, height: 44)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(isProcessing || manualCode.trimmingCharacters(in: .whitespacesAndNewlines).count < 4)
                }
            }
            .padding(.horizontal, 20)

            if let errorText {
                Text(errorText).font(.footnote).foregroundStyle(.red).padding(.horizontal, 24)
            }
            if let feedbackMessage {
                Label(feedbackMessage, systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.green)
            }
            Spacer()
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .navigationTitle("Link Device")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Approve Login?", isPresented: $showApproveAlert, presenting: pendingLookup) { info in
            Button("Approve") { confirmApproval(code: info.userCode) }
            Button("Cancel", role: .cancel) { pendingLookup = nil }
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

// MARK: - Native AVFoundation QR Scanner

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
            if !session.isRunning { session.startRunning() }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        let session = captureSession
        DispatchQueue.global(qos: .userInitiated).async {
            if session.isRunning { session.stopRunning() }
        }
    }

    private func configureCamera() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              captureSession.canAddInput(input) else { return }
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

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard Date().timeIntervalSince(lastScanTime) > 1.8,
              let readable = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = readable.stringValue,
              !value.isEmpty else { return }
        lastScanTime = Date()
        onCodeScanned?(value)
    }
}
