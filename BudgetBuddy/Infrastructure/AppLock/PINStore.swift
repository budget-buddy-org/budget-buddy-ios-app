import Foundation
import Security

enum PINStoreError: LocalizedError, Sendable {
    case tooManyAttempts(lockedUntil: Date)
    case noPINSet
    case keychainError(OSStatus)
    case invalidData

    var errorDescription: String? {
        switch self {
        case .tooManyAttempts(let date):
            let minutes = max(1, Int(ceil(date.timeIntervalSinceNow / 60)))
            return "Too many failed attempts. Try again in \(minutes) minute\(minutes == 1 ? "" : "s")."
        case .noPINSet:
            return "No PIN has been set."
        case .keychainError(let status):
            return "Keychain error (\(status))."
        case .invalidData:
            return "Stored PIN data is invalid."
        }
    }
}

protocol PINStore: Sendable {
    var hasPIN: Bool { get }
    var lockedUntil: Date? { get }
    var failedAttempts: Int { get }
    func setPIN(_ pin: String) throws
    func validatePIN(_ pin: String) throws -> Bool
    func clearPIN() throws
    func resetLockout()
}

// Thread-safe: Keychain calls are synchronous and internally thread-safe;
// UserDefaults access is documented as thread-safe by Apple.
nonisolated struct KeychainPINStore: PINStore, @unchecked Sendable {
    private let service = "org.BudgetBuddy.applock"
    private let account = "pin"
    private let attemptsKey = "applock.failedAttempts"
    private let lockedUntilKey = "applock.lockedUntil"
    private static let maxAttempts = 3
    private static let lockoutDuration: TimeInterval = 5 * 60

    var hasPIN: Bool {
        (try? readRaw()) != nil
    }

    var lockedUntil: Date? {
        let ts = UserDefaults.standard.double(forKey: lockedUntilKey)
        guard ts > 0 else { return nil }
        let date = Date(timeIntervalSince1970: ts)
        return date > Date() ? date : nil
    }

    var failedAttempts: Int {
        UserDefaults.standard.integer(forKey: attemptsKey)
    }

    func setPIN(_ pin: String) throws {
        guard let data = pin.data(using: .utf8) else {
            throw PINStoreError.invalidData
        }
        let query: [String: Any] = baseQuery
        let attrs: [String: Any] = [kSecValueData as String: data]

        let updateStatus = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw PINStoreError.keychainError(addStatus)
            }
        } else if updateStatus != errSecSuccess {
            throw PINStoreError.keychainError(updateStatus)
        }
        resetLockout()
    }

    func validatePIN(_ pin: String) throws -> Bool {
        if let lockout = lockedUntil {
            throw PINStoreError.tooManyAttempts(lockedUntil: lockout)
        }

        guard let storedPIN = try readRaw() else {
            throw PINStoreError.noPINSet
        }

        if pin == storedPIN {
            resetLockout()
            return true
        }

        let attempts = failedAttempts + 1
        UserDefaults.standard.set(attempts, forKey: attemptsKey)
        if attempts >= Self.maxAttempts {
            let until = Date().addingTimeInterval(Self.lockoutDuration)
            UserDefaults.standard.set(until.timeIntervalSince1970, forKey: lockedUntilKey)
        }
        return false
    }

    func clearPIN() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw PINStoreError.keychainError(status)
        }
        resetLockout()
    }

    func resetLockout() {
        UserDefaults.standard.removeObject(forKey: attemptsKey)
        UserDefaults.standard.removeObject(forKey: lockedUntilKey)
    }

    private func readRaw() throws -> String? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        switch status {
        case errSecSuccess:
            guard let data = item as? Data, let pin = String(data: data, encoding: .utf8) else {
                throw PINStoreError.invalidData
            }
            return pin
        case errSecItemNotFound:
            return nil
        default:
            throw PINStoreError.keychainError(status)
        }
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
    }
}
