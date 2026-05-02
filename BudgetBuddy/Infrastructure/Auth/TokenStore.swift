import Foundation
import Security

nonisolated protocol TokenStore: Sendable {
    func loadSession() throws -> AuthSession?
    func saveSession(_ session: AuthSession) throws
    func clearSession() throws
}

nonisolated enum TokenStoreError: LocalizedError, Sendable {
    case unexpectedStatus(OSStatus)
    case invalidPayload

    var errorDescription: String? {
        switch self {
        case .unexpectedStatus(let status):
            "Keychain operation failed with status \(status)."
        case .invalidPayload:
            "Stored auth session payload is invalid."
        }
    }
}

nonisolated struct KeychainTokenStore: TokenStore {
    private let service = "org.BudgetBuddy.auth"
    private let account = "primary-session"

    func loadSession() throws -> AuthSession? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        switch status {
        case errSecSuccess:
            guard let data = item as? Data else {
                throw TokenStoreError.invalidPayload
            }
            return try JSONDecoder().decode(AuthSession.self, from: data)
        case errSecItemNotFound:
            return nil
        default:
            throw TokenStoreError.unexpectedStatus(status)
        }
    }

    func saveSession(_ session: AuthSession) throws {
        let data = try JSONEncoder().encode(session)
        var query = baseQuery
        let attributes = [kSecValueData as String: data]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            query[kSecValueData as String] = data
            let addStatus = SecItemAdd(query as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw TokenStoreError.unexpectedStatus(addStatus)
            }
            return
        }

        guard updateStatus == errSecSuccess else {
            throw TokenStoreError.unexpectedStatus(updateStatus)
        }
    }

    func clearSession() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw TokenStoreError.unexpectedStatus(status)
        }
    }

    private nonisolated var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}
