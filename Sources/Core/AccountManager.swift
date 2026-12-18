import Foundation
import Security
import UIKit

enum AccountError: LocalizedError {
    case invalidURL
    case serverError(String)
    case unauthorized
    case encodingFailed
    case invalidImage

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid API server URL."
        case .serverError(let msg): return msg
        case .unauthorized: return "Your session has expired. Please sign in again."
        case .encodingFailed: return "Failed to encode request data."
        case .invalidImage: return "Could not process the selected image."
        }
    }
}

@MainActor
final class AccountManager: ObservableObject {
    @Published private(set) var currentUser: NviryaUser?
    @Published private(set) var isSyncing: Bool = false
    @Published private(set) var isBusy: Bool = false
    @Published private(set) var lastSyncDate: Date?
    @Published private(set) var sessions: [DeviceSession] = []
    @Published var errorMessage: String?



    var isSignedIn: Bool { currentUser != nil && authToken != nil }

    private let library: LibraryStore
    private let session: URLSession
    private var authToken: String?
    private var debouncedSyncTask: Task<Void, Never>?
    private var debouncedPrefsTask: Task<Void, Never>?

    private static let keychainService = "com.nvirya.music.auth"
    private static let keychainAccount = "session_token"
    private static let cachedUserKey = "nvirya_cached_user_json"
    private static let lastSyncDateKey = "nvirya_last_sync_date"
    private static let defaultBaseURL = "https://api.nvirya.com"

    init(library: LibraryStore) {
        self.library = library
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        self.session = URLSession(configuration: config)


        self.authToken = Self.readKeychainToken()
        self.currentUser = Self.readCachedUser()
        if let ts = UserDefaults.standard.object(forKey: Self.lastSyncDateKey) as? Double, ts > 0 {
            self.lastSyncDate = Date(timeIntervalSince1970: ts)
        }

        library.onMutation = { [weak self] in
            Task { @MainActor [weak self] in
                self?.scheduleDebouncedSync()
            }
        }

        if isSignedIn {
            Task { [weak self] in
                await self?.refreshProfileSilently()
            }
        }
    }

    // MARK: - Auth (Register / Login / Logout)

    func register(username: String, displayName: String, password: String) async throws {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }

        struct Body: Encodable {
            let username: String
            let displayName: String
            let password: String
            let deviceName: String
            let platform: String
        }
        struct Response: Decodable {
            let token: String
            let user: NviryaUser
        }

        let res: Response = try await requestJSON(
            method: "POST",
            path: "/api/v1/music/auth/register",
            body: Body(
                username: username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                deviceName: UIDevice.current.name,
                platform: "ios"
            ),
            authenticated: false
        )
        applySignedInSession(token: res.token, user: res.user)
        await syncNow()
    }

    func login(username: String, password: String) async throws {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }

        struct Body: Encodable {
            let username: String
            let password: String
            let deviceName: String
            let platform: String
        }
        struct Response: Decodable {
            let token: String
            let user: NviryaUser
        }

        let res: Response = try await requestJSON(
            method: "POST",
            path: "/api/v1/music/auth/login",
            body: Body(
                username: username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                password: password,
                deviceName: UIDevice.current.name,
                platform: "ios"
            ),
            authenticated: false
        )
        applySignedInSession(token: res.token, user: res.user)
        await syncNow()
    }

    func logout() async {
        debouncedSyncTask?.cancel()
        if authToken != nil {
            struct EmptyResp: Decodable { let ok: Bool? }
            let _: EmptyResp? = try? await requestJSON(
                method: "POST",
                path: "/api/v1/music/auth/logout",
                authenticated: true
            )
        }
        clearLocalSession()
    }

    // MARK: - Profile & Avatar

    func refreshProfileSilently() async {
        guard isSignedIn else { return }
        struct ProfileResp: Decodable {
            let user: NviryaUser
            let backupUpdatedAt: Int64?
        }
        do {
            let res: ProfileResp = try await requestJSON(
                method: "GET",
                path: "/api/v1/music/profile",
                authenticated: true
            )
            currentUser = res.user
            Self.saveCachedUser(res.user)
        } catch AccountError.unauthorized {
            clearLocalSession()
        } catch {
            // Offline or transient error — keep cached local user seamlessly
        }
    }

    func updateProfile(
        displayName: String? = nil,
        username: String? = nil,
        currentPassword: String? = nil,
        newPassword: String? = nil
    ) async throws {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }

        struct PatchBody: Encodable {
            let displayName: String?
            let username: String?
            let currentPassword: String?
            let newPassword: String?
        }
        struct PatchResp: Decodable {
            let user: NviryaUser
        }

        let res: PatchResp = try await requestJSON(
            method: "PATCH",
            path: "/api/v1/music/profile",
            body: PatchBody(
                displayName: displayName?.trimmingCharacters(in: .whitespacesAndNewlines),
                username: username?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                currentPassword: currentPassword,
                newPassword: newPassword
            ),
            authenticated: true
        )
        currentUser = res.user
        Self.saveCachedUser(res.user)
    }

    func uploadAvatar(imageData: Data) async throws {
        guard let rawImage = UIImage(data: imageData) else {
            throw AccountError.invalidImage
        }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }

        // Center-crop to 320x320 square JPEG @ 0.82 quality
        let targetSide: CGFloat = 320
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: targetSide, height: targetSide))
        let cropped = renderer.image { _ in
            let scale = max(targetSide / max(rawImage.size.width, 1), targetSide / max(rawImage.size.height, 1))
            let drawW = rawImage.size.width * scale
            let drawH = rawImage.size.height * scale
            let originX = (targetSide - drawW) * 0.5
            let originY = (targetSide - drawH) * 0.5
            rawImage.draw(in: CGRect(x: originX, y: originY, width: drawW, height: drawH))
        }

        guard let jpegData = cropped.jpegData(compressionQuality: 0.82) else {
            throw AccountError.invalidImage
        }

        struct AvatarBody: Encodable {
            let imageBase64: String
        }
        struct AvatarResp: Decodable {
            let user: NviryaUser
        }

        let res: AvatarResp = try await requestJSON(
            method: "POST",
            path: "/api/v1/music/profile/avatar",
            body: AvatarBody(imageBase64: jpegData.base64EncodedString()),
            authenticated: true
        )
        currentUser = res.user
        Self.saveCachedUser(res.user)
    }

    // MARK: - Sessions

    func fetchSessions() async {
        guard isSignedIn else { return }
        struct SessionsResp: Decodable {
            let sessions: [DeviceSession]
        }
        do {
            let res: SessionsResp = try await requestJSON(
                method: "GET",
                path: "/api/v1/music/sessions",
                authenticated: true
            )
            sessions = res.sessions
        } catch AccountError.unauthorized {
            clearLocalSession()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func revokeSession(tokenPrefix: String) async {
        guard isSignedIn else { return }
        struct RevokeResp: Decodable { let ok: Bool? }
        do {
            let _: RevokeResp = try await requestJSON(
                method: "DELETE",
                path: "/api/v1/music/sessions/\(tokenPrefix)",
                authenticated: true
            )
            sessions.removeAll { $0.tokenPrefix == tokenPrefix }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Cross-Device Quick Login (QR & NVIR-XXXX)

    func initDevicePairing() async throws -> DevicePairingInitResponse {
        struct InitBody: Encodable {
            let deviceName: String
            let platform: String
        }
        return try await requestJSON(
            method: "POST",
            path: "/api/v1/music/auth/device/init",
            body: InitBody(deviceName: UIDevice.current.name, platform: "ios"),
            authenticated: false
        )
    }

    func pollDevicePairing(secret: String) async throws -> Bool {
        let encoded = secret.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? secret
        let res: DevicePairingPollResponse = try await requestJSON(
            method: "GET",
            path: "/api/v1/music/auth/device/poll?secret=\(encoded)",
            authenticated: false
        )
        if res.status == "approved", let token = res.token, let user = res.user {
            applySignedInSession(token: token, user: user)
            await syncNow()
            return true
        }
        return false
    }

    func lookupDevicePairing(code: String) async throws -> DevicePairingLookupResponse {
        let cleaned = Self.extractPairCode(from: code)
        let encoded = cleaned.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? cleaned
        return try await requestJSON(
            method: "GET",
            path: "/api/v1/music/auth/device/lookup?code=\(encoded)",
            authenticated: true
        )
    }

    func approveDevicePairing(code: String) async throws -> String {
        let cleaned = Self.extractPairCode(from: code)
        struct ApproveBody: Encodable {
            let userCode: String
        }
        struct ApproveResp: Decodable {
            let ok: Bool
            let deviceName: String
            let platform: String
        }
        let res: ApproveResp = try await requestJSON(
            method: "POST",
            path: "/api/v1/music/auth/device/approve",
            body: ApproveBody(userCode: cleaned),
            authenticated: true
        )
        await fetchSessions()
        return res.deviceName
    }

    static func extractPairCode(from raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed),
           let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let codeItem = comps.queryItems?.first(where: { $0.name == "code" })?.value {
            return codeItem.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        }
        return trimmed.uppercased()
    }

    // MARK: - Smart-Merge Cloud Library Sync

    func scheduleDebouncedSync() {
        guard isSignedIn else { return }
        debouncedSyncTask?.cancel()
        debouncedSyncTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    func syncNow() async {
        guard isSignedIn, !isSyncing else { return }
        isSyncing = true
        errorMessage = nil
        defer { isSyncing = false }

        struct GetSyncResp: Decodable {
            let payload: SyncPayload?
            let updatedAt: Int64
        }
        struct PutSyncBody: Encodable {
            let payload: SyncPayload
            let updatedAt: Int64
        }
        struct PutSyncResp: Decodable {
            let ok: Bool
            let updatedAt: Int64
        }

        do {
            // 1. Pull remote snapshot and smart-merge with local LibraryStore
            let remoteResp: GetSyncResp = try await requestJSON(
                method: "GET",
                path: "/api/v1/music/sync",
                authenticated: true
            )
            if let remotePayload = remoteResp.payload {
                library.mergeRemotePayload(remotePayload)
            }

            // 2. Push merged snapshot back to cloud
            let merged = library.exportSyncPayload()
            let putRes: PutSyncResp = try await requestJSON(
                method: "PUT",
                path: "/api/v1/music/sync",
                body: PutSyncBody(payload: merged, updatedAt: merged.updatedAt),
                authenticated: true
            )

            let syncedAt = Date(timeIntervalSince1970: TimeInterval(putRes.updatedAt) / 1000.0)
            lastSyncDate = syncedAt
            UserDefaults.standard.set(syncedAt.timeIntervalSince1970, forKey: Self.lastSyncDateKey)
        } catch AccountError.unauthorized {
            clearLocalSession()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Cloud Preferences & Listening Stats (API v2.0)

    func scheduleDebouncedPreferencesSync(_ payload: SyncablePlayerPreferences) {
        guard isSignedIn else { return }
        debouncedPrefsTask?.cancel()
        debouncedPrefsTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            await self?.syncPreferences(payload)
        }
    }

    func syncPreferences(_ payload: SyncablePlayerPreferences) async {
        guard isSignedIn else { return }
        struct PutPrefsBody: Encodable {
            let preferences: SyncablePlayerPreferences
            let updatedAt: Int64
        }
        struct PutPrefsResp: Decodable {
            let ok: Bool
        }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let _: PutPrefsResp? = try? await requestJSON(
            method: "PUT",
            path: "/api/v1/music/preferences",
            body: PutPrefsBody(preferences: payload, updatedAt: nowMs),
            authenticated: true
        )
    }

    func pullPreferences() async -> SyncablePlayerPreferences? {
        guard isSignedIn else { return nil }
        struct GetPrefsResp: Decodable {
            let preferences: SyncablePlayerPreferences?
        }
        let resp: GetPrefsResp? = try? await requestJSON(
            method: "GET",
            path: "/api/v1/music/preferences",
            authenticated: true
        )
        return resp?.preferences
    }

    func scrobbleListeningEvent(_ record: ListeningEventRecord) async {
        guard isSignedIn else { return }
        struct ScrobbleBody: Encodable {
            let trackId: String
            let title: String
            let artist: String
            let artworkURL: String?
            let durationSeconds: Int
            let playedAt: Int64
        }
        struct ScrobbleResp: Decodable {
            let ok: Bool
        }
        let playedMs = Int64(record.playedAt.timeIntervalSince1970 * 1000)
        let _: ScrobbleResp? = try? await requestJSON(
            method: "POST",
            path: "/api/v1/music/stats/scrobble",
            body: ScrobbleBody(
                trackId: record.trackId,
                title: record.title,
                artist: record.artist,
                artworkURL: record.thumbnailURL,
                durationSeconds: record.durationSeconds,
                playedAt: playedMs
            ),
            authenticated: true
        )
    }

    // MARK: - Session & Keychain Persistence

    private func applySignedInSession(token: String, user: NviryaUser) {
        authToken = token
        currentUser = user
        Self.saveKeychainToken(token)
        Self.saveCachedUser(user)
    }

    private func clearLocalSession() {
        debouncedSyncTask?.cancel()
        authToken = nil
        currentUser = nil
        sessions = []
        lastSyncDate = nil
        Self.deleteKeychainToken()
        UserDefaults.standard.removeObject(forKey: Self.cachedUserKey)
        UserDefaults.standard.removeObject(forKey: Self.lastSyncDateKey)
    }

    private static func saveKeychainToken(_ token: String) {
        deleteKeychainToken()
        guard let data = token.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    private static func readKeychainToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func deleteKeychainToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
    }

    private static func saveCachedUser(_ user: NviryaUser) {
        if let data = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(data, forKey: cachedUserKey)
        }
    }

    private static func readCachedUser() -> NviryaUser? {
        guard let data = UserDefaults.standard.data(forKey: cachedUserKey) else { return nil }
        return try? JSONDecoder().decode(NviryaUser.self, from: data)
    }

    // MARK: - Networking

    private struct APIErrorBody: Decodable {
        let error: String?
    }

    private func buildURL(path: String) throws -> URL {
        let base = Self.defaultBaseURL
        guard !base.isEmpty, let url = URL(string: base + path) else {
            throw AccountError.invalidURL
        }
        return url
    }

    private func requestJSON<Response: Decodable>(
        method: String,
        path: String,
        authenticated: Bool
    ) async throws -> Response {
        let url = try buildURL(path: path)
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if authenticated {
            guard let token = authToken else { throw AccountError.unauthorized }
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return try await execute(req, authenticated: authenticated)
    }

    private func requestJSON<Body: Encodable, Response: Decodable>(
        method: String,
        path: String,
        body: Body,
        authenticated: Bool
    ) async throws -> Response {
        let url = try buildURL(path: path)
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if authenticated {
            guard let token = authToken else { throw AccountError.unauthorized }
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        guard let bodyData = try? JSONEncoder().encode(body) else {
            throw AccountError.encodingFailed
        }
        req.httpBody = bodyData
        return try await execute(req, authenticated: authenticated)
    }

    private func execute<Response: Decodable>(_ req: URLRequest, authenticated: Bool) async throws -> Response {
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw AccountError.serverError("Invalid server response.")
        }
        if http.statusCode == 401 && authenticated {
            throw AccountError.unauthorized
        }
        guard (200...299).contains(http.statusCode) else {
            if let errObj = try? JSONDecoder().decode(APIErrorBody.self, from: data),
               let msg = errObj.error, !msg.isEmpty {
                throw AccountError.serverError(msg)
            }
            throw AccountError.serverError("Server returned HTTP \(http.statusCode).")
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw AccountError.serverError("Failed to parse server response.")
        }
    }
}
