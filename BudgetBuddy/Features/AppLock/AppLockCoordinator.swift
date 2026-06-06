import FactoryKit
import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class AppLockCoordinator {
    private let biometricService: BiometricService
    private let pinStore: PINStore
    private let preferences: AppLockPreferences

    private(set) var isLocked: Bool = false
    private(set) var showPINEntry: Bool = false
    private(set) var pinError: String?
    private(set) var lockoutUntil: Date?
    private var isAuthenticating: Bool = false

    var isEnabled: Bool {
        preferences.isBiometricEnabled || preferences.isPINEnabled
    }

    var biometricType: BiometricType {
        biometricService.biometricType
    }

    var canUseBiometrics: Bool {
        preferences.isBiometricEnabled && biometricService.canEvaluate
    }

    var isBiometricEnabled: Bool { preferences.isBiometricEnabled }
    var isPINEnabled: Bool { preferences.isPINEnabled }
    var hasPIN: Bool { pinStore.hasPIN }

    init(
        biometricService: BiometricService? = nil,
        pinStore: PINStore? = nil,
        preferences: AppLockPreferences? = nil
    ) {
        self.biometricService = biometricService ?? Container.shared.biometricService()
        self.pinStore = pinStore ?? Container.shared.pinStore()
        self.preferences = preferences ?? Container.shared.appLockPreferences()
    }

    // MARK: - Lock / Unlock

    func lockIfEnabled() {
        guard isEnabled else { return }
        isLocked = true
        showPINEntry = false
        pinError = nil
        lockoutUntil = pinStore.lockedUntil
    }

    func shouldLockAfterBackground(since date: Date) -> Bool {
        guard isEnabled else { return false }
        return Date().timeIntervalSince(date) >= preferences.lockTimeout
    }

    func tryBiometricAuth() async {
        guard !isAuthenticating else { return }
        guard canUseBiometrics else {
            if preferences.isPINEnabled {
                showPINEntry = true
            }
            return
        }
        isAuthenticating = true
        defer { isAuthenticating = false }
        do {
            try await biometricService.authenticate(reason: "Unlock BudgetBuddy")
            unlock()
        } catch BiometricError.cancelled {
            if preferences.isPINEnabled {
                showPINEntry = true
            }
        } catch {
            Logger.core.debug("appLock: biometric auth failed — \(error)")
            if preferences.isPINEnabled {
                showPINEntry = true
            }
        }
    }

    func submitPIN(_ pin: String) {
        pinError = nil
        lockoutUntil = nil
        do {
            let valid = try pinStore.validatePIN(pin)
            if valid {
                unlock()
            } else {
                pinError = "Incorrect PIN"
                lockoutUntil = pinStore.lockedUntil
            }
        } catch PINStoreError.tooManyAttempts(let until) {
            lockoutUntil = until
            pinError = "Too many attempts. Try again later."
        } catch {
            pinError = error.localizedDescription
        }
    }

    func showPINEntryScreen() {
        showPINEntry = true
    }

    func showBiometricView() {
        showPINEntry = false
    }

    private func unlock() {
        isLocked = false
        showPINEntry = false
        pinError = nil
        lockoutUntil = nil
    }

    // MARK: - Settings management

    func enableBiometrics() {
        preferences.setBiometricEnabled(true)
    }

    func disableBiometrics() {
        preferences.setBiometricEnabled(false)
    }

    func enablePIN(_ pin: String) throws {
        try pinStore.setPIN(pin)
        preferences.setPINEnabled(true)
    }

    func disablePIN() throws {
        try pinStore.clearPIN()
        preferences.setPINEnabled(false)
    }

    /// Verifies a PIN against the stored one without changing lock state.
    /// Used by the PIN-change flow so views stay behind the coordinator.
    func verifyCurrentPIN(_ pin: String) throws -> Bool {
        try pinStore.validatePIN(pin)
    }
}
