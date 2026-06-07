import FactoryKit
import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class AppLockCoordinator {
    private let biometricService: BiometricService
    private let preferences: AppLockPreferences

    private(set) var isLocked: Bool = false
    private(set) var unlockFailed: Bool = false
    private var isAuthenticating: Bool = false

    /// Whether the user has opted into app lock.
    var isEnabled: Bool { preferences.isAppLockEnabled }

    /// Whether the device can actually authenticate (biometrics or passcode).
    var canEvaluate: Bool { biometricService.canEvaluate }

    /// Drives the unlock button's label/icon.
    var biometricType: BiometricType { biometricService.biometricType }

    init(
        biometricService: BiometricService? = nil,
        preferences: AppLockPreferences? = nil
    ) {
        self.biometricService = biometricService ?? Container.shared.biometricService()
        self.preferences = preferences ?? Container.shared.appLockPreferences()
    }

    // MARK: - Lock / Unlock

    func lockIfEnabled() {
        // Never lock if the device can't authenticate — that would be an
        // unrecoverable lockout (e.g. no passcode set).
        guard preferences.isAppLockEnabled, biometricService.canEvaluate else { return }
        isLocked = true
        unlockFailed = false
    }

    func shouldLockAfterBackground(since date: Date) -> Bool {
        guard preferences.isAppLockEnabled, biometricService.canEvaluate else { return false }
        return Date().timeIntervalSince(date) >= preferences.lockTimeout
    }

    func tryBiometricAuth() async {
        guard !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }
        do {
            try await biometricService.authenticate(reason: "Unlock BudgetBuddy")
            unlock()
        } catch BiometricError.cancelled {
            unlockFailed = true
        } catch {
            Logger.core.debug("appLock: authentication failed — \(error)")
            unlockFailed = true
        }
    }

    private func unlock() {
        isLocked = false
        unlockFailed = false
    }

    // MARK: - Settings management

    func setAppLockEnabled(_ enabled: Bool) {
        preferences.setAppLockEnabled(enabled)
    }
}
