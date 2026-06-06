import Foundation

protocol AppLockPreferences: Sendable {
    var isAppLockEnabled: Bool { get }
    var lockTimeout: TimeInterval { get }
    func setAppLockEnabled(_ enabled: Bool)
    func setLockTimeout(_ timeout: TimeInterval)
}

// UserDefaults access is thread-safe per Apple documentation.
nonisolated final class UserDefaultsAppLockPreferences: AppLockPreferences, @unchecked Sendable {
    private let defaults: UserDefaults
    private let enabledKey = "applock.enabled"
    private let timeoutKey = "applock.lockTimeout"

    static let defaultTimeout: TimeInterval = 60

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isAppLockEnabled: Bool { defaults.bool(forKey: enabledKey) }

    var lockTimeout: TimeInterval {
        let stored = defaults.double(forKey: timeoutKey)
        return stored > 0 ? stored : Self.defaultTimeout
    }

    func setAppLockEnabled(_ enabled: Bool) { defaults.set(enabled, forKey: enabledKey) }
    func setLockTimeout(_ timeout: TimeInterval) { defaults.set(timeout, forKey: timeoutKey) }
}
