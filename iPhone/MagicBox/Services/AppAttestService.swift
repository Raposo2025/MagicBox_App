import DeviceCheck
import Foundation
import OSLog

enum AppAttestRegistrationStatus: Equatable {
    case idle
    case checkingSupport
    case unsupported
    case alreadyRegistered
    case generatingKey
    case requestingChallenge
    case challengeReceived
    case attesting
    case attestationGenerated
    case registering
    case registered(environment: String, counter: Int)
    case failed(String)

    var title: String {
        switch self {
        case .idle:
            return "Idle"
        case .checkingSupport:
            return "Checking support…"
        case .unsupported:
            return "App Attest unsupported"
        case .alreadyRegistered:
            return "Already registered"
        case .generatingKey:
            return "Generating key…"
        case .requestingChallenge:
            return "Requesting challenge…"
        case .challengeReceived:
            return "Challenge received"
        case .attesting:
            return "Creating attestation…"
        case .attestationGenerated:
            return "Attestation generated"
        case .registering:
            return "Registering with backend…"
        case .registered(let environment, let counter):
            return "Registered (\(environment), counter \(counter))"
        case .failed:
            return "Registration failed"
        }
    }

    var detail: String? {
        if case .failed(let message) = self {
            return message
        }
        return nil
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
final class AppAttestService {
    private(set) var status: AppAttestRegistrationStatus = .idle

    var isRegistered: Bool {
        switch status {
        case .registered, .alreadyRegistered:
            return true
        default:
            return false
        }
    }

    private var registrationTask: Task<Void, Never>?

    private let apiClient: MagicBoxAPIClient
    private let keychain: KeychainStore
    private let attestService: DCAppAttestService

    init(
        apiClient: MagicBoxAPIClient = MagicBoxAPIClient(session: MagicBoxURLSession.shared),
        keychain: KeychainStore = KeychainStore(),
        attestService: DCAppAttestService = .shared
    ) {
        self.apiClient = apiClient
        self.keychain = keychain
        self.attestService = attestService
    }

    func ensureRegistered() async {
        if isRegistered {
            return
        }

        if let registrationTask {
            await registrationTask.value
            return
        }

        let task = Task { @MainActor in
            await self.performRegistration()
        }
        registrationTask = task
        await task.value
        registrationTask = nil
    }

    func retryRegistration() async {
        registrationTask?.cancel()
        registrationTask = nil
        status = .idle
        await ensureRegistered()
    }

    func recoverFromInvalidLocalKey() async throws {
        AppAttestTraceLog.log("APP_ATTEST KEY RECOVERY START")
        try clearLocalRegistration()
        registrationTask?.cancel()
        registrationTask = nil
        await ensureRegistered()

        guard isRegistered else {
            throw AppAttestServiceError.recoveryFailed
        }

        AppAttestTraceLog.log("APP_ATTEST KEY RECOVERY SUCCESS")
    }

    func clearLocalRegistration() throws {
        AppAttestTraceLog.log("APP_ATTEST CLEAR LOCAL REGISTRATION")
        try keychain.removeValue(forKey: AppAttestStorageKeys.keyId)
        try keychain.removeValue(forKey: AppAttestStorageKeys.isRegistered)
        status = .idle
    }

    private func performRegistration() async {
        if isRegistered {
            return
        }

        AppAttestTraceLog.log("APP_ATTEST START")
        status = .checkingSupport

        guard attestService.isSupported else {
            AppAttestTraceLog.log("APP_ATTEST isSupported = false")
            status = .unsupported
            return
        }

        AppAttestTraceLog.log("APP_ATTEST isSupported = true")

        do {
            if try isLocallyRegistered(), let existingKeyId = try loadKeyId() {
                AppAttestTraceLog.log("APP_ATTEST KEY ALREADY REGISTERED keyId=\(AppAttestTraceLog.redactedKeyIdPrefix(existingKeyId)) length=\(existingKeyId.count)")
                AppAttestTraceLog.log("APP_ATTEST NOTE local keyId presence does not prove Secure Enclave key validity")
                status = .alreadyRegistered
                return
            }

            let keyId = try await loadOrGenerateKeyId()
            let challenge = try await requestChallenge()
            let attestation = try await createAttestation(keyId: keyId, challenge: challenge)
            try await register(keyId: keyId, challenge: challenge, attestation: attestation)
        } catch {
            AppAttestTraceLog.logError(error, context: "APP_ATTEST REGISTRATION ERROR")
            status = .failed(usefulErrorMessage(from: error))
        }
    }

    // MARK: - Flow steps

    private func loadOrGenerateKeyId() async throws -> String {
        if let existing = try loadKeyId() {
            AppAttestTraceLog.log("APP_ATTEST keyId = \(AppAttestTraceLog.redactedKeyIdPrefix(existing)) length=\(existing.count)")
            return existing
        }

        status = .generatingKey
        let keyId = try await generateKey()
        try keychain.setString(keyId, forKey: AppAttestStorageKeys.keyId)
        AppAttestTraceLog.log("APP_ATTEST keyId = \(AppAttestTraceLog.redactedKeyIdPrefix(keyId)) length=\(keyId.count)")
        return keyId
    }

    private func requestChallenge() async throws -> String {
        status = .requestingChallenge
        let response = try await apiClient.fetchAppAttestChallenge()
        status = .challengeReceived
        AppAttestTraceLog.log("APP_ATTEST challenge received expiresIn=\(response.expiresIn) length=\(response.challenge.count)")
        return response.challenge
    }

    private func createAttestation(keyId: String, challenge: String) async throws -> Data {
        status = .attesting
        let clientDataHash = ChallengeHashing.sha256UTF8(challenge)
        AppAttestTraceLog.log("APP_ATTEST CLIENT DATA HASH READY bytes=\(clientDataHash.count)")
        let attestation = try await attestKey(keyId: keyId, clientDataHash: clientDataHash)
        status = .attestationGenerated
        AppAttestTraceLog.log("APP_ATTEST attestation generated bytes=\(attestation.count)")
        return attestation
    }

    private func register(keyId: String, challenge: String, attestation: Data) async throws {
        status = .registering

        do {
            let response = try await apiClient.registerAppAttest(
                challenge: challenge,
                keyId: keyId,
                attestationObject: attestation
            )
            try markRegistered()
            AppAttestTraceLog.log("APP_ATTEST registration successful environment=\(response.environment) counter=\(response.counter)")
            status = .registered(environment: response.environment, counter: response.counter)
        } catch let MagicBoxAPIError.httpStatus(_, code, _) where code == "KEY_ALREADY_REGISTERED" {
            try markRegistered()
            AppAttestTraceLog.log("APP_ATTEST registration successful (key already registered on server)")
            status = .registered(environment: "existing", counter: 0)
        }
    }

    // MARK: - DeviceCheck wrappers

    private func generateKey() async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            attestService.generateKey { keyId, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let keyId else {
                    continuation.resume(throwing: AppAttestServiceError.missingKeyId)
                    return
                }
                continuation.resume(returning: keyId)
            }
        }
    }

    private func attestKey(keyId: String, clientDataHash: Data) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            attestService.attestKey(keyId, clientDataHash: clientDataHash) { attestationObject, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let attestationObject else {
                    continuation.resume(throwing: AppAttestServiceError.missingAttestation)
                    return
                }
                continuation.resume(returning: attestationObject)
            }
        }
    }

    // MARK: - Persistence

    private func loadKeyId() throws -> String? {
        try keychain.string(forKey: AppAttestStorageKeys.keyId)
    }

    private func isLocallyRegistered() throws -> Bool {
        try keychain.string(forKey: AppAttestStorageKeys.isRegistered) == "1"
    }

    private func markRegistered() throws {
        try keychain.setString("1", forKey: AppAttestStorageKeys.isRegistered)
    }

    // MARK: - Errors

    private func usefulErrorMessage(from error: Error) -> String {
        if let apiError = error as? MagicBoxAPIError {
            return apiError.localizedDescription
        }
        if let keychainError = error as? KeychainStoreError {
            return keychainError.localizedDescription
        }
        if let dcError = error as? DCError {
            return "DeviceCheck \(dcError.code.rawValue): \(dcError.localizedDescription)"
        }
        let nsError = error as NSError
        return "\(nsError.domain) error \(nsError.code): \(nsError.localizedDescription)"
    }
}

enum AppAttestServiceError: LocalizedError {
    case missingKeyId
    case missingAttestation
    case recoveryFailed

    var errorDescription: String? {
        switch self {
        case .missingKeyId:
            return "App Attest did not return a keyId"
        case .missingAttestation:
            return "App Attest did not return an attestation object"
        case .recoveryFailed:
            return "App Attest key recovery failed"
        }
    }
}
