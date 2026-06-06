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

/// Keychain-backed PIN store.
///
/// The PIN is stored as a salted PBKDF2 hash (see ``PINHasher``), never in
/// plaintext. The rate-limit state (failed attempts + lockout deadline) lives
/// in the Keychain alongside the PIN rather than UserDefaults, so it cannot be
/// reset with a `defaults write` on a compromised device.
///
/// Thread-safe: Keychain calls are synchronous and internally thread-safe.
nonisolated struct KeychainPINStore: PINStore, @unchecked Sendable {
    private let service = "org.BudgetBuddy.applock"
    private let pinAccount = "pin"
    private let metaAccount = "pin.meta"
    private static let maxAttempts = 3
    private static let lockoutDuration: TimeInterval = 5 * 60

    private struct LockoutMeta: Codable {
        var failedAttempts: Int
        var lockedUntil: Double?
    }

    var hasPIN: Bool {
        guard let data = try? readData(account: pinAccount) else { return false }
        return data != nil
    }

    var lockedUntil: Date? {
        guard let ts = (try? readMeta())?.lockedUntil, ts > 0 else { return nil }
        let date = Date(timeIntervalSince1970: ts)
        return date > Date() ? date : nil
    }

    var failedAttempts: Int {
        (try? readMeta())?.failedAttempts ?? 0
    }

    func setPIN(_ pin: String) throws {
        try writeData(PINHasher.makeStoredBlob(pin: pin), account: pinAccount)
        resetLockout()
    }

    func validatePIN(_ pin: String) throws -> Bool {
        if let lockout = lockedUntil {
            throw PINStoreError.tooManyAttempts(lockedUntil: lockout)
        }

        guard let blob = try readData(account: pinAccount) else {
            throw PINStoreError.noPINSet
        }

        if PINHasher.verify(pin: pin, against: blob) {
            resetLockout()
            return true
        }

        var meta = (try? readMeta()) ?? LockoutMeta(failedAttempts: 0, lockedUntil: nil)
        meta.failedAttempts += 1
        if meta.failedAttempts >= Self.maxAttempts {
            meta.lockedUntil = Date().addingTimeInterval(Self.lockoutDuration).timeIntervalSince1970
        }
        try? writeMeta(meta)
        return false
    }

    func clearPIN() throws {
        let status = SecItemDelete(baseQuery(account: pinAccount) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw PINStoreError.keychainError(status)
        }
        resetLockout()
    }

    func resetLockout() {
        _ = SecItemDelete(baseQuery(account: metaAccount) as CFDictionary)
    }

    // MARK: - Lockout metadata

    private func readMeta() throws -> LockoutMeta? {
        guard let data = try readData(account: metaAccount) else { return nil }
        return try? JSONDecoder().decode(LockoutMeta.self, from: data)
    }

    private func writeMeta(_ meta: LockoutMeta) throws {
        try writeData(try JSONEncoder().encode(meta), account: metaAccount)
    }

    // MARK: - Keychain primitives

    private func readData(account: String) throws -> Data? {
        var query = baseQuery(account: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        switch status {
        case errSecSuccess:
            guard let data = item as? Data else { throw PINStoreError.invalidData }
            return data
        case errSecItemNotFound:
            return nil
        default:
            throw PINStoreError.keychainError(status)
        }
    }

    private func writeData(_ data: Data, account: String) throws {
        let query = baseQuery(account: account)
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
    }

    private func baseQuery(account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
    }
}
