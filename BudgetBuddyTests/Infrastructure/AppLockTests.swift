import Foundation
import Testing
@testable import BudgetBuddy

// MARK: - PINStore tests

@Suite("PINStore")
struct PINStoreTests {

    @Test("hasPIN is false when no PIN has been set")
    func hasPINIsFalseInitially() {
        let store = StubPINStore()
        #expect(!store.hasPIN)
    }

    @Test("setPIN and validatePIN return true for correct PIN")
    func setPINAndValidate() throws {
        let store = StubPINStore()
        try store.setPIN("1234")
        #expect(store.hasPIN)
        let valid = try store.validatePIN("1234")
        #expect(valid)
    }

    @Test("validatePIN returns false for wrong PIN")
    func validateWrongPIN() throws {
        let store = StubPINStore()
        try store.setPIN("1234")
        let valid = try store.validatePIN("9999")
        #expect(!valid)
    }

    @Test("clearPIN removes stored PIN")
    func clearPIN() throws {
        let store = StubPINStore()
        try store.setPIN("1234")
        try store.clearPIN()
        #expect(!store.hasPIN)
    }

    @Test("failed attempts count increments on wrong PIN")
    func failedAttemptsCount() throws {
        let store = StubPINStore()
        try store.setPIN("1234")
        _ = try store.validatePIN("9999")
        _ = try store.validatePIN("9999")
        #expect(store.failedAttempts == 2)
    }

    @Test("lockout applied after max failed attempts")
    func lockoutAfterMaxAttempts() throws {
        let store = StubPINStore(maxAttempts: 3)
        try store.setPIN("1234")
        _ = try store.validatePIN("wrong")
        _ = try store.validatePIN("wrong")
        _ = try store.validatePIN("wrong")
        #expect(store.lockedUntil != nil)
    }

    @Test("tooManyAttempts error thrown when locked out")
    func tooManyAttemptsError() throws {
        let store = StubPINStore(maxAttempts: 3)
        try store.setPIN("1234")
        _ = try store.validatePIN("wrong")
        _ = try store.validatePIN("wrong")
        _ = try store.validatePIN("wrong")
        #expect(throws: PINStoreError.self) {
            _ = try store.validatePIN("wrong")
        }
    }

    @Test("resetLockout clears failed attempts and lockout")
    func resetLockout() throws {
        let store = StubPINStore(maxAttempts: 1)
        try store.setPIN("1234")
        _ = try store.validatePIN("wrong")
        store.resetLockout()
        #expect(store.failedAttempts == 0)
        #expect(store.lockedUntil == nil)
    }

    @Test("noPINSet error thrown when validating without PIN")
    func validateWithoutPIN() {
        let store = StubPINStore()
        #expect(throws: PINStoreError.self) {
            _ = try store.validatePIN("1234")
        }
    }
}

// MARK: - AppLockCoordinator tests

@MainActor
@Suite("AppLockCoordinator")
struct AppLockCoordinatorTests {

    @Test("isLocked false when no auth method is enabled")
    func notLockedWhenDisabled() {
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: StubPINStore(),
            preferences: StubAppLockPreferences(biometric: false, pin: false)
        )
        coordinator.lockIfEnabled()
        #expect(!coordinator.isLocked)
    }

    @Test("isLocked true when PIN is enabled and lockIfEnabled called")
    func lockedWhenPINEnabled() {
        let prefs = StubAppLockPreferences(biometric: false, pin: true)
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: StubPINStore(),
            preferences: prefs
        )
        coordinator.lockIfEnabled()
        #expect(coordinator.isLocked)
    }

    @Test("shouldLockAfterBackground returns false when disabled")
    func noLockAfterBackgroundWhenDisabled() {
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: StubPINStore(),
            preferences: StubAppLockPreferences(biometric: false, pin: false)
        )
        let longAgo = Date().addingTimeInterval(-300)
        #expect(!coordinator.shouldLockAfterBackground(since: longAgo))
    }

    @Test("shouldLockAfterBackground returns true after timeout elapsed")
    func lockAfterTimeoutElapsed() {
        let prefs = StubAppLockPreferences(biometric: false, pin: true, timeout: 30)
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: StubPINStore(),
            preferences: prefs
        )
        let longAgo = Date().addingTimeInterval(-60)
        #expect(coordinator.shouldLockAfterBackground(since: longAgo))
    }

    @Test("shouldLockAfterBackground returns false before timeout elapses")
    func noLockBeforeTimeoutElapsed() {
        let prefs = StubAppLockPreferences(biometric: false, pin: true, timeout: 300)
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: StubPINStore(),
            preferences: prefs
        )
        let recentlyBackgrounded = Date().addingTimeInterval(-10)
        #expect(!coordinator.shouldLockAfterBackground(since: recentlyBackgrounded))
    }

    @Test("submitPIN unlocks with correct PIN")
    func submitCorrectPIN() throws {
        let store = StubPINStore()
        try store.setPIN("1234")
        let prefs = StubAppLockPreferences(biometric: false, pin: true)
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: store,
            preferences: prefs
        )
        coordinator.lockIfEnabled()
        coordinator.submitPIN("1234")
        #expect(!coordinator.isLocked)
        #expect(coordinator.pinError == nil)
    }

    @Test("submitPIN sets pinError on wrong PIN")
    func submitWrongPIN() throws {
        let store = StubPINStore()
        try store.setPIN("1234")
        let prefs = StubAppLockPreferences(biometric: false, pin: true)
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: store,
            preferences: prefs
        )
        coordinator.lockIfEnabled()
        coordinator.submitPIN("9999")
        #expect(coordinator.isLocked)
        #expect(coordinator.pinError != nil)
    }

    @Test("enablePIN stores PIN and sets preference")
    func enablePIN() throws {
        let store = StubPINStore()
        let prefs = StubAppLockPreferences(biometric: false, pin: false)
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: store,
            preferences: prefs
        )
        try coordinator.enablePIN("5678")
        #expect(store.hasPIN)
        #expect(prefs.isPINEnabled)
    }

    @Test("disablePIN clears PIN and preference")
    func disablePIN() throws {
        let store = StubPINStore()
        try store.setPIN("5678")
        let prefs = StubAppLockPreferences(biometric: false, pin: true)
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: store,
            preferences: prefs
        )
        try coordinator.disablePIN()
        #expect(!store.hasPIN)
        #expect(!prefs.isPINEnabled)
    }

    @Test("changePIN returns false for wrong old PIN")
    func changePINWrongOld() throws {
        let store = StubPINStore()
        try store.setPIN("1234")
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: store,
            preferences: StubAppLockPreferences()
        )
        let changed = try coordinator.changePIN(from: "9999", to: "5678")
        #expect(!changed)
    }

    @Test("changePIN succeeds with correct old PIN")
    func changePINCorrectOld() throws {
        let store = StubPINStore()
        try store.setPIN("1234")
        let coordinator = AppLockCoordinator(
            biometricService: StubBiometricService(),
            pinStore: store,
            preferences: StubAppLockPreferences()
        )
        let changed = try coordinator.changePIN(from: "1234", to: "5678")
        #expect(changed)
        let valid = try store.validatePIN("5678")
        #expect(valid)
    }
}

// MARK: - Test doubles

final class StubPINStore: PINStore, @unchecked Sendable {
    private var storedPIN: String?
    private var storedFailedAttempts: Int = 0
    private var storedLockedUntil: Date?
    private let maxAttempts: Int

    init(maxAttempts: Int = 3) {
        self.maxAttempts = maxAttempts
    }

    var hasPIN: Bool { storedPIN != nil }
    var lockedUntil: Date? { storedLockedUntil.flatMap { $0 > Date() ? $0 : nil } }
    var failedAttempts: Int { storedFailedAttempts }

    func setPIN(_ pin: String) throws {
        storedPIN = pin
        resetLockout()
    }

    func validatePIN(_ pin: String) throws -> Bool {
        if let locked = lockedUntil {
            throw PINStoreError.tooManyAttempts(lockedUntil: locked)
        }
        guard let stored = storedPIN else { throw PINStoreError.noPINSet }
        if pin == stored {
            resetLockout()
            return true
        }
        storedFailedAttempts += 1
        if storedFailedAttempts >= maxAttempts {
            storedLockedUntil = Date().addingTimeInterval(5 * 60)
        }
        return false
    }

    func clearPIN() throws {
        storedPIN = nil
        resetLockout()
    }

    func resetLockout() {
        storedFailedAttempts = 0
        storedLockedUntil = nil
    }
}

struct StubBiometricService: BiometricService {
    var biometricType: BiometricType { .none }
    var canEvaluate: Bool { false }
    func authenticate(reason _: String) async throws { throw BiometricError.notAvailable }
}

final class StubAppLockPreferences: AppLockPreferences, @unchecked Sendable {
    private(set) var isBiometricEnabled: Bool
    private(set) var isPINEnabled: Bool
    var lockTimeout: TimeInterval

    init(biometric: Bool = false, pin: Bool = false, timeout: TimeInterval = 60) {
        isBiometricEnabled = biometric
        isPINEnabled = pin
        lockTimeout = timeout
    }

    func setBiometricEnabled(_ enabled: Bool) { isBiometricEnabled = enabled }
    func setPINEnabled(_ enabled: Bool) { isPINEnabled = enabled }
    func setLockTimeout(_ timeout: TimeInterval) { lockTimeout = timeout }
}
