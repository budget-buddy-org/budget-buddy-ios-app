import Foundation

protocol AppLockPreferences: Sendable {
    var isBiometricEnabled: Bool { get }
    var isPINEnabled: Bool { get }
    var lockTimeout: TimeInterval { get }
    func setBiometricEnabled(_ enabled: Bool)
    func setPINEnabled(_ enabled: Bool)
    func setLockTimeout(_ timeout: TimeInterval)
}

// UserDefaults access is thread-safe per Apple documentation.
nonisolated final class UserDefaultsAppLockPreferences: AppLockPreferences, @unchecked Sendable {
    private let defaults: UserDefaults
    private let biometricKey = "applock.biometricEnabled"
    private let pinKey = "applock.pinEnabled"
    private let timeoutKey = "applock.lockTimeout"

    static let defaultTimeout: TimeInterval = 60

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isBiometricEnabled: Bool { defaults.bool(forKey: biometricKey) }
    var isPINEnabled: Bool { defaults.bool(forKey: pinKey) }

    var lockTimeout: TimeInterval {
        let stored = defaults.double(forKey: timeoutKey)
        return stored > 0 ? stored : Self.defaultTimeout
    }

    func setBiometricEnabled(_ enabled: Bool) { defaults.set(enabled, forKey: biometricKey) }
    func setPINEnabled(_ enabled: Bool) { defaults.set(enabled, forKey: pinKey) }
    func setLockTimeout(_ timeout: TimeInterval) { defaults.set(timeout, forKey: timeoutKey) }
}
