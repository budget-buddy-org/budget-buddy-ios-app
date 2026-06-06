import Foundation
import Testing
@testable import BudgetBuddy

// MARK: - AppLockCoordinator tests

@MainActor
@Suite("AppLockCoordinator")
struct AppLockCoordinatorTests {

    @Test("does not lock when app lock is disabled")
    func notLockedWhenDisabled() {
        let coordinator = makeCoordinator(
            biometric: StubBiometricService(canEvaluate: true),
            preferences: StubAppLockPreferences(enabled: false)
        )
        coordinator.lockIfEnabled()
        #expect(!coordinator.isLocked)
    }

    @Test("locks when enabled and the device can authenticate")
    func locksWhenEnabled() {
        let coordinator = makeCoordinator(
            biometric: StubBiometricService(canEvaluate: true),
            preferences: StubAppLockPreferences(enabled: true)
        )
        coordinator.lockIfEnabled()
        #expect(coordinator.isLocked)
    }

    @Test("does not lock when enabled but the device cannot authenticate")
    func doesNotLockWithoutAuthCapability() {
        let coordinator = makeCoordinator(
            biometric: StubBiometricService(canEvaluate: false),
            preferences: StubAppLockPreferences(enabled: true)
        )
        coordinator.lockIfEnabled()
        #expect(!coordinator.isLocked)
    }

    @Test("shouldLockAfterBackground respects enablement, capability and timeout", arguments: [
        BackgroundLockScenario(enabled: false, canEvaluate: true, timeout: 60, elapsed: 300, expected: false),
        BackgroundLockScenario(enabled: true, canEvaluate: false, timeout: 60, elapsed: 300, expected: false),
        BackgroundLockScenario(enabled: true, canEvaluate: true, timeout: 30, elapsed: 60, expected: true),
        BackgroundLockScenario(enabled: true, canEvaluate: true, timeout: 300, elapsed: 10, expected: false),
    ])
    func shouldLockAfterBackground(_ scenario: BackgroundLockScenario) {
        let coordinator = makeCoordinator(
            biometric: StubBiometricService(canEvaluate: scenario.canEvaluate),
            preferences: StubAppLockPreferences(enabled: scenario.enabled, timeout: scenario.timeout)
        )
        let backgroundedAt = Date().addingTimeInterval(-scenario.elapsed)
        #expect(coordinator.shouldLockAfterBackground(since: backgroundedAt) == scenario.expected)
    }

    @Test("tryBiometricAuth unlocks on success")
    func unlocksOnSuccess() async {
        let coordinator = makeCoordinator(
            biometric: StubBiometricService(biometricType: .faceID, canEvaluate: true, authError: nil),
            preferences: StubAppLockPreferences(enabled: true)
        )
        coordinator.lockIfEnabled()
        await coordinator.tryBiometricAuth()
        #expect(!coordinator.isLocked)
        #expect(!coordinator.unlockFailed)
    }

    @Test("tryBiometricAuth keeps the app locked when authentication is cancelled")
    func staysLockedOnCancel() async {
        let coordinator = makeCoordinator(
            biometric: StubBiometricService(biometricType: .faceID, canEvaluate: true, authError: .cancelled),
            preferences: StubAppLockPreferences(enabled: true)
        )
        coordinator.lockIfEnabled()
        await coordinator.tryBiometricAuth()
        #expect(coordinator.isLocked)
        #expect(coordinator.unlockFailed)
    }

    @Test("setAppLockEnabled persists the preference")
    func setAppLockEnabledPersists() {
        let prefs = StubAppLockPreferences(enabled: false)
        let coordinator = makeCoordinator(preferences: prefs)
        coordinator.setAppLockEnabled(true)
        #expect(prefs.isAppLockEnabled)
    }

    // MARK: - Helpers

    private func makeCoordinator(
        biometric: StubBiometricService = StubBiometricService(),
        preferences: StubAppLockPreferences = StubAppLockPreferences()
    ) -> AppLockCoordinator {
        AppLockCoordinator(biometricService: biometric, preferences: preferences)
    }
}

// MARK: - Test doubles

/// Input for the parameterized `shouldLockAfterBackground` test.
struct BackgroundLockScenario: Sendable, CustomTestStringConvertible {
    let enabled: Bool
    let canEvaluate: Bool
    let timeout: TimeInterval
    let elapsed: TimeInterval
    let expected: Bool

    var testDescription: String {
        "enabled=\(enabled) canEvaluate=\(canEvaluate) timeout=\(Int(timeout))s elapsed=\(Int(elapsed))s → \(expected)"
    }
}

struct StubBiometricService: BiometricService {
    var biometricType: BiometricType = .none
    var canEvaluate: Bool = false
    var authError: BiometricError? = .notAvailable

    func authenticate(reason _: String) async throws {
        if let authError {
            throw authError
        }
    }
}

final class StubAppLockPreferences: AppLockPreferences, @unchecked Sendable {
    private(set) var isAppLockEnabled: Bool
    var lockTimeout: TimeInterval

    init(enabled: Bool = false, timeout: TimeInterval = 60) {
        isAppLockEnabled = enabled
        lockTimeout = timeout
    }

    func setAppLockEnabled(_ enabled: Bool) { isAppLockEnabled = enabled }
    func setLockTimeout(_ timeout: TimeInterval) { lockTimeout = timeout }
}
