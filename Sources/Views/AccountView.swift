import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import PhotosUI
import SwiftUI

// MARK: - Top-Right Apple Music-Style Account Avatar Button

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
                                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
                        )
                } else {
                    Text(user.initials)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 32, height: 32)
                        .background(Color(uiColor: .systemGray2), in: Circle())
                }
            } else {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 24, weight: .regular))
                    .foregroundStyle(Brand.accent)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Account")
    }
}

// MARK: - Main Account Sheet (Apple Music Account Style)

struct AccountView: View {
    @EnvironmentObject private var account: AccountManager
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    @State private var showAuthSheet: Bool = false
    @State private var authStartsInRegister: Bool = false
    @State private var showQuickPairReceiveSheet: Bool = false
    @State private var showApproveDeviceSheet: Bool = false
    @State private var showEditProfileSheet: Bool = false
    @State private var showServerEditor: Bool = false
    @State private var serverDraftURL: String = ""
    @State private var selectedAvatarItem: PhotosPickerItem?
    @State private var showSignOutConfirm: Bool = false
    @State private var statusBanner: String?

    private var appVersionText: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "5.2.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "52"
        return "v\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                if let user = account.currentUser, account.isSignedIn {
                    signedInSections(user: user)
                } else {
                    signedOutSections
                }

                serverAndVersionSection
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Brand.accent)
                }
            }
            .sheet(isPresented: $showAuthSheet) {
                AuthFormSheet(initialRegisterMode: authStartsInRegister)
            }
            .sheet(isPresented: $showQuickPairReceiveSheet) {
                QuickPairReceiveSheet()
            }
            .sheet(isPresented: $showApproveDeviceSheet) {
                ApproveDevicePairingSheet()
            }
            .sheet(isPresented: $showEditProfileSheet) {
                EditProfileSheet()
            }
            .alert("Sync Server URL", isPresented: $showServerEditor) {
                TextField("https://api.nvirya.com", text: $serverDraftURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Save") {
                    let trimmed = serverDraftURL.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        account.apiBaseURL = trimmed
                    }
                }
                Button("Reset Default") {
                    account.apiBaseURL = "https://api.nvirya.com"
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Self-hosted Nvirya Music Sync API endpoint.")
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
    }

    // MARK: - Signed-Out Sections

    @ViewBuilder
    private var signedOutSections: some View {
        Section {
            VStack(spacing: 14) {
                Image(systemName: "person.crop.circle.badge.plus")
                    .font(.system(size: 46, weight: .light))
                    .foregroundStyle(Brand.accent)
                    .padding(.top, 6)

                VStack(spacing: 5) {
                    Text("Nvirya Cloud Sync")
                        .font(.title3.bold())
                        .foregroundStyle(Color.primary)

                    Text("Optional free sync for favorites, playlists & settings across iOS, Android & Windows.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 10) {
                    Button {
                        authStartsInRegister = false
                        showAuthSheet = true
                    } label: {
                        Text("Sign In / Create Account")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Brand.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        showQuickPairReceiveSheet = true
                    } label: {
                        Label("Quick Pair (QR / Code)", systemImage: "qrcode")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Brand.accent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(
                                Color(uiColor: .secondarySystemFill),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
        } footer: {
            Text("Nvirya Music is local-first. You can skip signing in and use the app offline indefinitely.")
        }
    }

    // MARK: - Signed-In Sections

    @ViewBuilder
    private func signedInSections(user: NviryaUser) -> some View {
        // Profile Header Card (matching Apple Music Account card)
        Section {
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
                                .background(Color(uiColor: .systemGray2), in: Circle())
                        }

                        Image(systemName: "camera.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 22, height: 22)
                            .background(Brand.accent, in: Circle())
                            .overlay(Circle().strokeBorder(Color(uiColor: .systemBackground), lineWidth: 1.5))
                    }
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 3) {
                    Text(user.displayName)
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text("@\(user.username)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button("Edit") {
                    showEditProfileSheet = true
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Brand.accent)
            }
            .padding(.vertical, 4)
        }

        if let err = account.errorMessage, !err.isEmpty {
            Section {
                Label(err, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Brand.accent)
            }
        }

        if let banner = statusBanner {
            Section {
                Label(banner, systemImage: "checkmark.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(.green)
            }
        }

        // Cloud Sync Card
        Section("Cloud Sync") {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(syncStatusText)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.primary)
                    Text("\(library.favorites.count) Favorites · \(library.playlists.count) Playlists · \(library.savedAlbums.count) Albums")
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
                    HStack(spacing: 6) {
                        if account.isSyncing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.subheadline.weight(.semibold))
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

        // Cross-Device Pairing (Approve Flow)
        Section("Cross-Device Pairing") {
            Button {
                showApproveDeviceSheet = true
            } label: {
                Label("Link Another Device (Scan QR / Code)", systemImage: "qrcode.viewfinder")
                    .foregroundStyle(Brand.accent)
            }
        }

        // Linked Devices List
        Section("Linked Devices") {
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
                            .frame(width: 28)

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

        // Sign Out
        Section {
            Button(role: .destructive) {
                showSignOutConfirm = true
            } label: {
                Text("Sign Out")
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    // MARK: - Server & App Version Footer Section

    private var serverAndVersionSection: some View {
        Section("App & Sync Server") {
            Button {
                serverDraftURL = account.apiBaseURL
                showServerEditor = true
            } label: {
                HStack {
                    Text("Sync Server")
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Text(account.apiBaseURL.replacingOccurrences(of: "https://", with: ""))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(.plain)

            HStack {
                Text("App Version")
                    .foregroundStyle(Color.primary)
                Spacer()
                Text(appVersionText)
                    .font(.subheadline.monospacedDigit())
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

// MARK: - Sign In / Create Account Sheet

private struct AuthFormSheet: View {
    let initialRegisterMode: Bool

    @EnvironmentObject private var account: AccountManager
    @Environment(\.dismiss) private var dismiss

    @State private var isRegister: Bool = false
    @State private var displayName: String = ""
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var localError: String?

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
        NavigationStack {
            Form {
                Section {
                    Picker("Mode", selection: $isRegister) {
                        Text("Sign In").tag(false)
                        Text("Create Account").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }

                Section {
                    if isRegister {
                        TextField("Display Name", text: $displayName)
                            .textContentType(.name)
                    }

                    TextField("Username", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.username)

                    SecureField("Password (min 6 chars)", text: $password)
                        .textContentType(isRegister ? .newPassword : .password)
                } footer: {
                    if isRegister {
                        Text("No email required. Username uses 3-24 lowercase letters, numbers, underscores, or dots. Keep a local backup if you forget your password.")
                    } else {
                        Text("Sign in with your Nvirya Music username and password.")
                    }
                }

                if let localError {
                    Section {
                        Text(localError)
                            .font(.footnote)
                            .foregroundStyle(Brand.accent)
                    }
                }

                Section {
                    Button {
                        submit()
                    } label: {
                        HStack {
                            Spacer()
                            if account.isBusy {
                                ProgressView()
                            } else {
                                Text(isRegister ? "Create Account" : "Sign In")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                    }
                    .disabled(!canSubmit)
                }
            }
            .navigationTitle(isRegister ? "Create Account" : "Sign In")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                isRegister = initialRegisterMode
            }
        }
    }

    private func submit() {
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

// MARK: - Edit Profile & Change Password Sheet

private struct EditProfileSheet: View {
    @EnvironmentObject private var account: AccountManager
    @Environment(\.dismiss) private var dismiss

    @State private var displayName: String = ""
    @State private var username: String = ""
    @State private var currentPassword: String = ""
    @State private var newPassword: String = ""
    @State private var localError: String?

    var body: some View {
        NavigationStack {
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
                            .foregroundStyle(Brand.accent)
                    }
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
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

// MARK: - Quick Pair Receive Sheet (Displays QR + NVIR-XXXX & Polls Automatically)

private struct QuickPairReceiveSheet: View {
    @EnvironmentObject private var account: AccountManager
    @Environment(\.dismiss) private var dismiss

    @State private var pairing: DevicePairingInitResponse?
    @State private var remainingSeconds: Int = 300
    @State private var errorText: String?
    @State private var pollTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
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
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { startPairingFlow() }
            .onDisappear { pollTask?.cancel() }
        }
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

// MARK: - Approve Another Device Sheet (Native QR Scanner + Manual Code)

private struct ApproveDevicePairingSheet: View {
    @EnvironmentObject private var account: AccountManager
    @Environment(\.dismiss) private var dismiss

    @State private var manualCode: String = ""
    @State private var pendingLookup: DevicePairingLookupResponse?
    @State private var showApproveAlert: Bool = false
    @State private var isProcessing: Bool = false
    @State private var feedbackMessage: String?
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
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
                                    .frame(width: 72, height: 44)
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
                        .foregroundStyle(Brand.accent)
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
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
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
