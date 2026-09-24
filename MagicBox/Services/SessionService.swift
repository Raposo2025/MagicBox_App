import CryptoKit
import DeviceCheck
import Foundation
import OSLog

enum SessionAuthenticationStatus: Equatable {
    case idle
    case requestingChallenge
    case generatingAssertion
    case creatingSession
    case authenticated(expiresIn: Int)
    case failed(String)

    var title: String {
        switch self {
        case .idle:
            return "Session idle"
        case .requestingChallenge:
            return "Requesting session challenge…"
        case .generatingAssertion:
            return "Generating assertion…"
        case .creatingSession:
            return "Creating session…"
        case .authenticated:
            return "Session authenticated"
        case .failed(let message):
            return "Session failed: \(message)"
        }
    }

    var detail: String? {
        nil
    }

    var isFailure: Bool {
        if case .failed = self {
            return true
        }
        return false
    }
}

@MainActor
@Observable
final class SessionService {
    private(set) var status: SessionAuthenticationStatus = .idle

    var isAuthenticated: Bool {
        if case .authenticated = status, sessionToken != nil {
            return true
        }
        return false
    }

    private var sessionToken: String?
    private var authenticationTask: Task<Void, Never>?
    private var didAttemptKeyRecovery = false

    private let apiClient: MagicBoxAPIClient
    private let keychain: KeychainStore
    private let attestService: DCAppAttestService
    private let cookieStorage: HTTPCookieStorage
    private let appAttestRecovery: AppAttestService?

    init(
        apiClient: MagicBoxAPIClient = MagicBoxAPIClient(session: MagicBoxURLSession.shared),
        keychain: KeychainStore = KeychainStore(),
        attestService: DCAppAttestService = .shared,
        cookieStorage: HTTPCookieStorage = .shared,
        appAttestRecovery: AppAttestService? = nil
    ) {
        self.apiClient = apiClient
        self.keychain = keychain
        self.attestService = attestService
        self.cookieStorage = cookieStorage
        self.appAttestRecovery = appAttestRecovery
    }

    func ensureAuthenticated() async {
        if isAuthenticated {
            return
        }

        if let authenticationTask {
            await authenticationTask.value
            return
        }

        let task = Task { @MainActor in
            await self.performAuthentication()
        }
        authenticationTask = task
        await task.value
        authenticationTask = nil
    }

    func authenticate() async {
        await ensureAuthenticated()
    }

    private func performAuthentication() async {
        if isAuthenticated {
            return
        }

        AppAttestTraceLog.log("SESSION START")

        do {
            try await runAuthenticationAttempt()
            AppAttestTraceLog.log("SESSION SUCCESS")
        } catch {
            AppAttestTraceLog.logError(error, context: "SESSION ERROR")

            if !didAttemptKeyRecovery,
               shouldRecoverAppAttestKey(after: error),
               let appAttestRecovery {
                didAttemptKeyRecovery = true
                AppAttestTraceLog.log("APP_ATTEST KEY RECOVERY ATTEMPT")

                do {
                    try await appAttestRecovery.recoverFromInvalidLocalKey()
                    try await runAuthenticationAttempt()
                    AppAttestTraceLog.log("SESSION SUCCESS after key recovery")
                    return
                } catch {
                    AppAttestTraceLog.logError(error, context: "SESSION ERROR after key recovery")
                    status = .failed(usefulErrorMessage(from: error))
                    return
                }
            }

            status = .failed(usefulErrorMessage(from: error))
        }
    }

    private func runAuthenticationAttempt() async throws {
        guard attestService.isSupported else {
            throw SessionServiceError.appAttestUnsupported
        }

        AppAttestTraceLog.log("APP_ATTEST isSupported = true")

        let keyId = try requireRegisteredKeyId()
        AppAttestTraceLog.log("APP_ATTEST keyId = \(AppAttestTraceLog.redactedKeyIdPrefix(keyId)) length=\(keyId.count)")

        status = .requestingChallenge
        AppAttestTraceLog.log("SESSION REQUEST START path=/api/session/challenge")
        let challengeResponse = try await apiClient.fetchSessionChallenge()
        let challenge = challengeResponse.challenge
        AppAttestTraceLog.log("SESSION REQUEST RESPONSE challengeLength=\(challenge.count) expiresIn=\(challengeResponse.expiresIn)")

        status = .generatingAssertion
        let challengeData = Data(challenge.utf8)
        let clientDataHash = Data(SHA256.hash(data: challengeData))
        AppAttestTraceLog.log("APP_ATTEST GENERATE ASSERTION START")
        AppAttestTraceLog.log("APP_ATTEST CLIENT DATA HASH READY bytes=\(clientDataHash.count) challengeUTF8Bytes=\(challengeData.count)")

        guard clientDataHash.count == 32, !clientDataHash.isEmpty else {
            throw SessionServiceError.invalidClientDataHash
        }

        let assertion: Data
        do {
            assertion = try await generateAssertion(keyId: keyId, clientDataHash: clientDataHash)
            AppAttestTraceLog.log("APP_ATTEST GENERATE ASSERTION SUCCESS bytes=\(assertion.count)")
        } catch {
            AppAttestTraceLog.log("APP_ATTEST GENERATE ASSERTION ERROR")
            AppAttestTraceLog.logError(error, context: "generateAssertion")
            throw error
        }

        status = .creatingSession
        AppAttestTraceLog.log("SESSION REQUEST START path=/api/session/create")
        let sessionResponse = try await apiClient.createSession(
            challenge: challenge,
            keyId: keyId,
            assertion: assertion
        )
        AppAttestTraceLog.log("SESSION REQUEST RESPONSE sidPrefix=\(AppAttestTraceLog.redactedKeyIdPrefix(sessionResponse.sid)) expiresIn=\(sessionResponse.expiresIn)")

        guard let cookieInfo = SessionCookieStore.cookieInfo(
            for: APIConfiguration.baseURL,
            cookieStorage: cookieStorage
        ) else {
            throw SessionServiceError.missingSessionCookie
        }

        sessionToken = sessionResponse.token
        logCookieInfo(cookieInfo, expiresIn: sessionResponse.expiresIn)
        status = .authenticated(expiresIn: sessionResponse.expiresIn)
    }

    func retryAuthentication() async {
        authenticationTask?.cancel()
        authenticationTask = nil
        didAttemptKeyRecovery = false
        status = .idle
        sessionToken = nil
        await ensureAuthenticated()
    }

    func bootstrapWebViewSession() async throws {
        guard let sessionToken else {
            throw SessionServiceError.missingSessionToken
        }

        try await apiClient.bootstrapSession(bearerToken: sessionToken)

        guard SessionCookieStore.cookieInfo(
            for: APIConfiguration.baseURL,
            cookieStorage: cookieStorage
        ) != nil else {
            throw SessionServiceError.missingSessionCookie
        }

        AppAttestTraceLog.log("WebView session bootstrapped cookie=\(APIConfiguration.sessionCookieName)")
    }

    private func requireRegisteredKeyId() throws -> String {
        guard try keychain.string(forKey: AppAttestStorageKeys.isRegistered) == "1" else {
            throw SessionServiceError.appAttestNotRegistered
        }

        guard let keyId = try keychain.string(forKey: AppAttestStorageKeys.keyId), !keyId.isEmpty else {
            throw SessionServiceError.missingKeyId
        }

        return keyId
    }

    private func generateAssertion(keyId: String, clientDataHash: Data) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            attestService.generateAssertion(keyId, clientDataHash: clientDataHash) { assertion, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let assertion else {
                    continuation.resume(throwing: SessionServiceError.missingAssertion)
                    return
                }
                continuation.resume(returning: assertion)
            }
        }
    }

    private func logCookieInfo(_ cookieInfo: SessionCookieInfo, expiresIn: Int) {
        if let expiresAt = cookieInfo.expiresAt {
            AppAttestTraceLog.log("Session cookie stored name=\(cookieInfo.name) expiresAt=\(expiresAt.formatted()) serverExpiresIn=\(expiresIn)s")
        } else {
            AppAttestTraceLog.log("Session cookie stored name=\(cookieInfo.name) expiresAt=session serverExpiresIn=\(expiresIn)s")
        }
    }

    private func shouldRecoverAppAttestKey(after error: Error) -> Bool {
        if AppAttestTraceLog.isRecoverableDeviceCheckError(error) {
            return true
        }

        if case let MagicBoxAPIError.httpStatus(status, code, _) = error,
           status == 401,
           code == "INVALID_ASSERTION" {
            AppAttestTraceLog.log("APP_ATTEST KEY RECOVERY TRIGGER reason=INVALID_ASSERTION")
            return true
        }

        return false
    }

    private func usefulErrorMessage(from error: Error) -> String {
        if let sessionError = error as? SessionServiceError {
            return sessionError.localizedDescription ?? "Unknown session error"
        }
        if let apiError = error as? MagicBoxAPIError {
            return apiError.localizedDescription
        }
        if let keychainError = error as? KeychainStoreError {
            return keychainError.localizedDescription
        }
        if let appAttestError = error as? AppAttestServiceError {
            return appAttestError.localizedDescription ?? "App Attest recovery failed"
        }
        if let dcError = error as? DCError {
            return "DeviceCheck error \(dcError.code.rawValue): \(dcError.localizedDescription)"
        }
        let nsError = error as NSError
        return "\(nsError.domain) error \(nsError.code): \(nsError.localizedDescription)"
    }
}

enum SessionServiceError: LocalizedError {
    case appAttestNotRegistered
    case appAttestUnsupported
    case missingKeyId
    case missingAssertion
    case missingSessionCookie
    case missingSessionToken
    case invalidClientDataHash

    var errorDescription: String? {
        switch self {
        case .appAttestNotRegistered:
            return "App Attest registration is required before creating a session"
        case .appAttestUnsupported:
            return "App Attest is not supported on this device"
        case .missingKeyId:
            return "No App Attest keyId is stored locally"
        case .missingAssertion:
            return "App Attest did not return an assertion"
        case .missingSessionCookie:
            return "Session cookie was not stored after authentication"
        case .missingSessionToken:
            return "Session token is not available"
        case .invalidClientDataHash:
            return "App Attest client data hash was invalid"
        }
    }
}
