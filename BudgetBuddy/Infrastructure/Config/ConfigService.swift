import Foundation

nonisolated protocol ConfigService: Sendable {
    func load() throws -> AppRuntimeConfig
}

nonisolated enum ConfigServiceError: LocalizedError, Sendable {
    case invalidValue(key: String)

    var errorDescription: String? {
        switch self {
        case .invalidValue(let key):
            "Invalid configuration value for \(key)."
        }
    }
}

nonisolated struct BundleConfigService: ConfigService {
    func load() throws -> AppRuntimeConfig {
        let bundle = Bundle.main
        let environment = ProcessInfo.processInfo.environment

        let apiBaseURL = try urlValue(
            environment["BUDGET_BUDDY_API_BASE_URL"] ?? bundle.object(forInfoDictionaryKey: "BUDGET_BUDDY_API_BASE_URL") as? String,
            key: "BUDGET_BUDDY_API_BASE_URL",
            fallback: "http://localhost:8080"
        )
        let oidcIssuer = try urlValue(
            environment["BUDGET_BUDDY_OIDC_ISSUER"] ?? bundle.object(forInfoDictionaryKey: "BUDGET_BUDDY_OIDC_ISSUER") as? String,
            key: "BUDGET_BUDDY_OIDC_ISSUER",
            fallback: "http://localhost:8080/realms/budget-buddy"
        )
        let clientID = stringValue(
            environment["BUDGET_BUDDY_OIDC_CLIENT_ID"] ?? bundle.object(forInfoDictionaryKey: "BUDGET_BUDDY_OIDC_CLIENT_ID") as? String,
            fallback: "budget-buddy-native"
        )
        let scopes = stringValue(
            environment["BUDGET_BUDDY_OIDC_SCOPES"] ?? bundle.object(forInfoDictionaryKey: "BUDGET_BUDDY_OIDC_SCOPES") as? String,
            fallback: "openid profile email offline_access"
        )
        let callbackScheme = stringValue(
            environment["BUDGET_BUDDY_CALLBACK_SCHEME"] ?? bundle.object(forInfoDictionaryKey: "BUDGET_BUDDY_CALLBACK_SCHEME") as? String,
            fallback: "budgetbuddy"
        )

        return AppRuntimeConfig(
            apiBaseURL: apiBaseURL,
            oidcIssuer: oidcIssuer,
            oidcClientID: clientID,
            oidcScopes: scopes,
            callbackScheme: callbackScheme
        )
    }

    private nonisolated func stringValue(_ value: String?, fallback: String) -> String {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return fallback
        }
        return trimmed
    }

    private nonisolated func urlValue(_ value: String?, key: String, fallback: String) throws -> URL {
        let rawValue = stringValue(value, fallback: fallback)
        guard let url = URL(string: rawValue) else {
            throw ConfigServiceError.invalidValue(key: key)
        }
        return url
    }

}
