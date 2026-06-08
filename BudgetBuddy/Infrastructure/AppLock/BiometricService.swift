import Foundation
import LocalAuthentication

nonisolated enum BiometricType: Sendable {
    case faceID
    case touchID
    case none
}

nonisolated enum BiometricError: LocalizedError, Sendable {
    case notAvailable
    case notEnrolled
    case cancelled
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .notAvailable:
            "Biometric authentication is not available on this device."
        case .notEnrolled:
            "No biometric data is enrolled. Please set up Face ID or Touch ID in Settings."
        case .cancelled:
            "Authentication was cancelled."
        case .failed(let reason):
            reason
        }
    }
}

nonisolated protocol BiometricService: Sendable {
    var biometricType: BiometricType { get }
    var canEvaluate: Bool { get }
    func authenticate(reason: String) async throws
}

nonisolated struct LiveBiometricService: BiometricService {
    var biometricType: BiometricType {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return .none
        }
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        default: return .none
        }
    }

    var canEvaluate: Bool {
        let context = LAContext()
        var error: NSError?
        // `.deviceOwnerAuthentication` is satisfiable by biometrics *or* the
        // device passcode, so app lock is usable whenever a passcode is set.
        return context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    func authenticate(reason: String) async throws {
        let context = LAContext()
        var policyError: NSError?

        // `.deviceOwnerAuthentication` adds automatic fallback to the device
        // passcode (validated in the Secure Enclave) when biometrics fail or
        // are unavailable — the app never sees the passcode.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &policyError) else {
            let code = (policyError as? LAError)?.code
            throw code == .biometryNotEnrolled ? BiometricError.notEnrolled : BiometricError.notAvailable
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: reason
            ) { success, error in
                if success {
                    continuation.resume()
                } else if let laError = error as? LAError {
                    switch laError.code {
                    case .userCancel, .systemCancel, .appCancel:
                        continuation.resume(throwing: BiometricError.cancelled)
                    default:
                        continuation.resume(throwing: BiometricError.failed(laError.localizedDescription))
                    }
                } else {
                    continuation.resume(throwing: BiometricError.failed(error?.localizedDescription ?? "Unknown error"))
                }
            }
        }
    }
}
