import Foundation

nonisolated protocol ConfigService: Sendable {
    func load() throws -> AppRuntimeConfig
}

nonisolated enum ConfigServiceError: LocalizedError, Sendable {
    case missingValue(key: String)
    case invalidValue(key: String)

    var errorDescription: String? {
        switch self {
        case .missingValue(let key):
            "Missing required configuration value for \(key)."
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
            environment["API_BASE_URL"] ?? bundle.object(forInfoDictionaryKey: "API_BASE_URL") as? String,
            key: "API_BASE_URL"
        )
        
        let oidcIssuer = try urlValue(
            environment["OIDC_ISSUER"] ?? bundle.object(forInfoDictionaryKey: "OIDC_ISSUER") as? String,
            key: "OIDC_ISSUER"
        )
        
        let clientID = try requiredStringValue(
            environment["OIDC_CLIENT_ID"] ?? bundle.object(forInfoDictionaryKey: "OIDC_CLIENT_ID") as? String,
            key: "OIDC_CLIENT_ID"
        )
        
        let scopes = stringValue(
            environment["OIDC_SCOPES"] ?? bundle.object(forInfoDictionaryKey: "OIDC_SCOPES") as? String,
            fallback: "openid profile email offline_access"
        )
        
        let callbackScheme = stringValue(
            environment["CALLBACK_SCHEME"] ?? bundle.object(forInfoDictionaryKey: "CALLBACK_SCHEME") as? String,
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

    private nonisolated func requiredStringValue(_ value: String?, key: String) throws -> String {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            throw ConfigServiceError.missingValue(key: key)
        }
        return trimmed
    }

    private nonisolated func urlValue(_ value: String?, key: String) throws -> URL {
        let rawValue = try requiredStringValue(value, key: key)
        guard let url = URL(string: rawValue) else {
            throw ConfigServiceError.invalidValue(key: key)
        }
        return url
    }

}
