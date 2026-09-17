import DeviceCheck
import Foundation
import OSLog

enum AppAttestTraceLog {
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "MagicBox",
        category: "AppAttestTrace"
    )

    static func log(_ message: String) {
        logger.info("\(message, privacy: .public)")
        print(message)
    }

    static func logError(_ error: Error, context: String) {
        let nsError = error as NSError
        log("APP_ATTEST ERROR context=\(context)")
        log("AppAttest error domain: \(nsError.domain)")
        log("AppAttest error code: \(nsError.code)")
        log("AppAttest error description: \(nsError.localizedDescription)")
        log("AppAttest error reason: \(nsError.localizedFailureReason ?? "nil")")
        log("AppAttest error suggestion: \(nsError.localizedRecoverySuggestion ?? "nil")")
        log("AppAttest error userInfo: \(sanitizeUserInfo(nsError.userInfo))")

        if let dcError = error as? DCError {
            log("AppAttest DCError.code: \(dcError.code.rawValue) (\(dcErrorCodeName(dcError.code)))")
        }
    }

    static func redactedKeyIdPrefix(_ keyId: String) -> String {
        let prefix = String(keyId.prefix(8))
        return prefix.isEmpty ? "(empty)" : "\(prefix)…"
    }

    static func isRecoverableDeviceCheckError(_ error: Error) -> Bool {
        guard let dcError = error as? DCError else {
            let nsError = error as NSError
            return nsError.domain == DCError.errorDomain
                && (nsError.code == DCError.Code.invalidKey.rawValue
                    || nsError.code == DCError.Code.invalidInput.rawValue)
        }
        return dcError.code == .invalidKey || dcError.code == .invalidInput
    }

    private static func dcErrorCodeName(_ code: DCError.Code) -> String {
        switch code {
        case .featureUnsupported: return "featureUnsupported"
        case .unknownSystemFailure: return "unknownSystemFailure"
        case .invalidInput: return "invalidInput"
        case .invalidKey: return "invalidKey"
        case .serverUnavailable: return "serverUnavailable"
        @unknown default: return "unknown"
        }
    }

    private static func sanitizeUserInfo(_ userInfo: [String: Any]) -> [String: String] {
        userInfo.reduce(into: [String: String]()) { result, entry in
            let key = entry.key
            let valueDescription: String
            if key.localizedCaseInsensitiveContains("token")
                || key.localizedCaseInsensitiveContains("key")
                || key.localizedCaseInsensitiveContains("secret")
                || key.localizedCaseInsensitiveContains("assertion")
                || key.localizedCaseInsensitiveContains("attestation") {
                valueDescription = "<redacted>"
            } else {
                valueDescription = String(describing: entry.value)
            }
            result[key] = valueDescription
        }
    }
}
