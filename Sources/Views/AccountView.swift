import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import PhotosUI
import SwiftUI

// MARK: - Inline Apple Music-Style Account Avatar Button (Sits Level with Large Title)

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
                    ArtworkImageView(candidates: [url], size: 28, cornerRadius: 14)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
                        )
                } else {
                    Text(user.initials)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 28, height: 28)
                        .background(Color(uiColor: .systemGray2), in: Circle())
                }
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 26, weight: .regular))
                    .foregroundStyle(Brand.accent)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Account")
    }
}

/// Zero-jitter frosted glass header bar that simply fades in/out on scroll
/// without mutating UINavigationBar layout mid-flick.
struct FloatingGlassHeaderBar: View {
    let title: String
    let isVisible: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color.primary)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(.ultraThinMaterial, ignoresSafeAreaEdges: .top)
            Divider()
                .opacity(0.35)
        }
        .opacity(isVisible ? 1 : 0)
        .animation(.easeInOut(duration: 0.20), value: isVisible)
        .allowsHitTesting(false)
    }
}

// MARK: - Main Account Sheet (All Sub-Flows Use NavigationLink Push — Zero Nested-Sheet Drop Bug)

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
    @State private var selectedAvatarItem: PhotosPickerItem?
    @State private var showSignOutConfirm: Bool = false
    @State private var showAudioFXSheet: Bool = false
    @State private var showPlayerStudioSheet: Bool = false
    @State private var showRecapSheet: Bool = false
    @State private var statusBanner: String?

    private var appVersionText: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "5.4.7"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "65"
        return "v\(short) (\(build))"
    }

    var body: some View {
        NavigationStack(path: $router.path) {
            List {
                if let user = account.currentUser, account.isSignedIn {
                    profileHeaderSection(user: user)
                    audioFXSection
                    playbackQuickSection
                    cloudAndDevicesSections
                    aboutSection
                    signOutSection
                } else {
                    signedOutSections
                    audioFXSection
                    playbackQuickSection
                    aboutSection
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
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
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Brand.accent)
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
        .tint(Brand.accent)
    }

    // MARK: - Signed-Out Sections

    @ViewBuilder
    private var signedOutSections: some View {
        Section {
            VStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Brand.accent, Color(red: 0.08, green: 0.16, blue: 0.48)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(height: 112)
                        .overlay(
                            Circle()
                                .fill(Color.white.opacity(0.10))
                                .frame(width: 140, height: 140)
                                .offset(x: 90, y: -30)
                        )
                        .clipped()

                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.18))
                                .frame(width: 56, height: 56)
                            Image(systemName: "waveform.circle.fill")
                                .font(.system(size: 32, weight: .bold))
                                .foregroundStyle(Color.white)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Nvirya ID")
                                .font(.title3.weight(.heavy))
                                .foregroundStyle(Color.white)
                            Text("Sync themes, playlists, listening recap & devices.")
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.82))
                                .lineLimit(2)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 4)

                VStack(spacing: 10) {
                    Button {
                        Haptics.light()
                        router.path.append(AccountRoute.signIn)
                    } label: {
                        Text("Sign In")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(Brand.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.borderless)

                    Button {
                        Haptics.light()
                        router.path.append(AccountRoute.createAccount)
                    } label: {
                        Text("Create Account")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Brand.accent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(
                                Brand.accent.opacity(0.10),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.borderless)

                    Button {
                        Haptics.light()
                        router.path.append(AccountRoute.quickPair)
                    } label: {
                        Label("Quick Pair with QR or Code", systemImage: "qrcode")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(
                                Color(uiColor: .secondarySystemFill),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.top, 2)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
        } footer: {
            Text("Nvirya Music is local-first. Signing in is completely optional.")
        }
    }

    // MARK: - Signed-In Profile Header (Compact Apple ID Style)

    @ViewBuilder
    private func profileHeaderSection(user: NviryaUser) -> some View {
        Section {
            HStack(spacing: 14) {
                PhotosPicker(selection: $selectedAvatarItem, matching: .images, photoLibrary: .shared()) {
                    ZStack(alignment: .bottomTrailing) {
                        if let avatar = user.avatarURL, let url = URL(string: avatar) {
                            ArtworkImageView(candidates: [url], size: 60, cornerRadius: 30)
                                .overlay(Circle().strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.75))
                        } else {
                            Text(user.initials)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(Color.white)
                                .frame(width: 60, height: 60)
                                .background(
                                    LinearGradient(
                                        colors: [Brand.accent, Brand.accent.opacity(0.75)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    in: Circle()
                                )
                        }

                        Image(systemName: "camera.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 20, height: 20)
                            .background(Brand.accent, in: Circle())
                            .overlay(Circle().strokeBorder(Color(uiColor: .secondarySystemGroupedBackground), lineWidth: 1.5))
                    }
                }
                .buttonStyle(.borderless)

                VStack(alignment: .leading, spacing: 3) {
                    Text(user.displayName)
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)

                    Text("@\(user.username)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Text("\(library.favorites.count) Favorites · \(library.playlists.count) Playlists · \(library.savedAlbums.count) Albums")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    Haptics.light()
                    router.path.append(AccountRoute.editProfile)
                } label: {
                    Text("Edit")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Brand.accent.opacity(0.10), in: Capsule(style: .continuous))
                }
                .buttonStyle(.borderless)
            }
            .padding(.vertical, 4)
        }

        if let err = account.errorMessage, !err.isEmpty {
            Section {
                Label(err, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }

        if let banner = statusBanner {
            Section {
                Label(banner, systemImage: "checkmark.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(.green)
            }
        }
    }

    // MARK: - Audio FX Section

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

    private var audioFXSection: some View {
        Section("Player & Audio") {
            Button {
                Haptics.light()
                showPlayerStudioSheet = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "paintpalette.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Player Studio")
                            .font(.body)
                            .foregroundStyle(Color.primary)
                        Text("\(theme.playerStyle.title) · \(theme.coverMode.title) · \(theme.seekBarStyle.title)")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                Haptics.light()
                showRecapSheet = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Listening Recap")
                            .font(.body)
                            .foregroundStyle(Color.primary)
                        Text("Listener ID · Top Tracks · Listening Streak")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                Haptics.light()
                showAudioFXSheet = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sound & Effects")
                            .font(.body)
                            .foregroundStyle(Color.primary)
                        Text(audioFXSummaryText)
                            .font(.caption)
                            .foregroundStyle(audioFX.hasActiveEffects ? Brand.accent : Color.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Playback & Experience Quick Toggles

    private var playbackQuickSection: some View {
        Section("Playback & Studio") {
            Toggle(isOn: $theme.transportFadeEnabled) {
                HStack(spacing: 12) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Brand.accent)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Smooth Play/Pause Fade")
                            .font(.body)
                            .foregroundStyle(Color.primary)
                        Text("Gentle volume ramp on transport controls")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                    }
                }
            }

            HStack(spacing: 12) {
                Image(systemName: "pin.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Brand.accent)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Speed Dial Pins")
                        .font(.body)
                        .foregroundStyle(Color.primary)
                    Text("Pin favorite songs from the player menu")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                Text("\(theme.speedDialTracks.count)/9")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Color.secondary)
            }
        }
    }

    // MARK: - Cloud Sync & Linked Devices

    @ViewBuilder
    private var cloudAndDevicesSections: some View {
        Section("Cloud Sync") {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(syncStatusText)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.primary)
                    Text("Favorites, playlists, and saved albums")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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
                    HStack(spacing: 5) {
                        if account.isSyncing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.caption.weight(.semibold))
                        }
                        Text("Sync Now")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(Brand.accent)
                }
                .buttonStyle(.plain)
                .disabled(account.isSyncing)
            }
            .padding(.vertical, 2)
        }

        Section("Devices") {
            NavigationLink {
                ApproveDevicePairingView()
            } label: {
                Label("Link Another Device (QR / Code)", systemImage: "qrcode.viewfinder")
                    .foregroundStyle(Brand.accent)
            }

            if account.sessions.isEmpty {
                HStack {
                    Text("No active sessions loaded")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Refresh") {
                        Task { await account.fetchSessions() }
                    }
                    .font(.subheadline)
                    .foregroundStyle(Brand.accent)
                }
            } else {
                ForEach(account.sessions) { item in
                    HStack(spacing: 12) {
                        Image(systemName: item.iconName)
                            .font(.title3)
                            .foregroundStyle(item.isCurrent ? Brand.accent : Color.secondary)
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(item.deviceName)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.primary)
                                if item.isCurrent {
                                    Text("This Device")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(Brand.accent)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Brand.accent.opacity(0.12), in: Capsule())
                                }
                            }
                            Text("\(item.platform.uppercased()) · Active \(item.formattedLastActive)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        if !item.isCurrent {
                            Button(role: .destructive) {
                                Haptics.medium()
                                Task { await account.revokeSession(tokenPrefix: item.tokenPrefix) }
                            } label: {
                                Label("Revoke", systemImage: "xmark.circle")
                            }
                        }
                    }
                }
            }
        }
    }

    private var signOutSection: some View {
        Section {
            Button(role: .destructive) {
                showSignOutConfirm = true
            } label: {
                Text("Sign Out")
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    // MARK: - About Section

    private var aboutSection: some View {
        Section("About") {
            HStack {
                Text("Version")
                    .foregroundStyle(Color.primary)
                Spacer()
                Text(appVersionText)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            if let websiteURL = URL(string: "https://nvirya.com") {
                Link(destination: websiteURL) {
                    HStack(spacing: 6) {
                        Text("Website")
                            .foregroundStyle(Color.primary)
                        Spacer()
                        Text("nvirya.com")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            if let repoURL = URL(string: "https://github.com/Saiky988/NviryaMusic-iOS") {
                Link(destination: repoURL) {
                    HStack(spacing: 6) {
                        Text("Source Code")
                            .foregroundStyle(Color.primary)
                        Spacer()
                        Text("Saiky988/NviryaMusic-iOS")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            HStack {
                Text("Developer")
                    .foregroundStyle(Color.primary)
                Spacer()
                Text("Tuấn Khang (@Saiky988)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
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

// MARK: - Native iOS Sign In / Create Account Screen (NavigationLink Push — Never Auto-Dismisses)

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
        ScrollView {
            VStack(spacing: 24) {
                // Remade Nvirya Studio Auth Hero Banner
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Brand.accent, Color(red: 0.07, green: 0.14, blue: 0.44)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            ZStack {
                                Circle()
                                    .stroke(Color.white.opacity(0.12), lineWidth: 1.5)
                                    .frame(width: 210, height: 210)
                                    .offset(x: 110, y: -40)
                                Circle()
                                    .fill(Color.white.opacity(0.08))
                                    .frame(width: 120, height: 120)
                                    .offset(x: -115, y: 50)
                            }
                        )
                        .clipped()
                        .shadow(color: Brand.accent.opacity(0.28), radius: 18, y: 8)

                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.18))
                                .frame(width: 62, height: 62)
                            Image(systemName: isRegister ? "person.badge.plus" : "waveform.circle.fill")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(Color.white)
                        }

                        Text(isRegister ? "Create Nvirya ID" : "Welcome to Nvirya")
                            .font(.title2.weight(.heavy))
                            .foregroundStyle(Color.white)

                        Text(isRegister
                             ? "One account for your themes, DSP, recap & playlists."
                             : "Sign in to restore your themes, library & listening recap.")
                            .font(.caption)
                            .foregroundStyle(Color.white.opacity(0.84))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 18)
                    }
                    .padding(.vertical, 22)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                // Mode Switcher
                Picker("Mode", selection: $isRegister) {
                    Text("Sign In").tag(false)
                    Text("Create Account").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)

                // Native iOS Input Card
                VStack(spacing: 14) {
                    if isRegister {
                        inputRow(icon: "person") {
                            TextField("Display Name", text: $displayName)
                                .textContentType(.name)
                                .submitLabel(.next)
                                .focused($focusedField, equals: .displayName)
                                .onSubmit { focusedField = .username }
                        }
                    }

                    inputRow(icon: "at") {
                        TextField("Username", text: $username)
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
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            } else {
                                SecureField("Password", text: $password)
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
                                .foregroundStyle(.secondary)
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
                            .font(.footnote)
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(.red)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                                    .font(.headline)
                            }
                        }
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            canSubmit ? Brand.accent : Brand.accent.opacity(0.38),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSubmit)

                    Text(isRegister
                         ? "No email required. Username uses 3-24 lowercase letters, numbers, underscores, or dots."
                         : "Keep a local backup if you forget your password.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                .padding(.horizontal, 20)
            }
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(isRegister ? "Create Account" : "Sign In")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            isRegister = initialRegisterMode
        }
        .onChange(of: isRegister) { _ in
            localError = nil
        }
    }

    private func inputRow<Content: View>(icon: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 20)

            content()
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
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
        Form {
            Section("Profile") {
                TextField("Display Name", text: $displayName)
                TextField("Username", text: $username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            Section("Change Password (Optional)") {
                SecureField("Current Password", text: $currentPassword)
                SecureField("New Password (min 6 chars)", text: $newPassword)
            }

            if let localError {
                Section {
                    Text(localError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
        }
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
                        .shadow(color: Color.black.opacity(0.10), radius: 12, y: 4)
                }

                VStack(spacing: 6) {
                    Text(pairing.userCode)
                        .font(.system(size: 30, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.primary)

                    Text("Scan this QR code or enter the code on a signed-in device.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }

                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Waiting for approval · \(Track.formatTime(Double(max(remainingSeconds, 0))))")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
            } else if let errorText {
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text(errorText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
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
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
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
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    TextField("NVIR-XXXX", text: $manualCode)
                        .font(.body.monospaced())
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Button {
                        handleScannedOrEnteredCode(manualCode)
                    } label: {
                        if isProcessing {
                            ProgressView()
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
        .background(Color(uiColor: .systemBackground))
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
        view.backgroundColor = .secondarySystemBackground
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
