import Foundation

nonisolated protocol RuntimeEnvironmentStore: Sendable {
    func load() throws -> AppRuntimeConfig
    func overrides() -> RuntimeEnvironmentOverrides
    func setOverrides(apiBaseURL: String, oidcIssuer: String) throws
    func clearOverrides()
}

nonisolated struct RuntimeEnvironmentOverrides: Sendable, Equatable {
    let apiBaseURL: String?
    let oidcIssuer: String?

    static let empty = RuntimeEnvironmentOverrides(apiBaseURL: nil, oidcIssuer: nil)
}

// UserDefaults access is thread-safe per Apple documentation.
nonisolated final class UserDefaultsRuntimeEnvironmentStore: RuntimeEnvironmentStore, @unchecked Sendable {
    private let defaults: UserDefaults
    private let configService: ConfigService
    private let apiBaseURLKey = "runtimeEnvironment.apiBaseURL"
    private let oidcIssuerKey = "runtimeEnvironment.oidcIssuer"

    init(
        defaults: UserDefaults = .standard,
        configService: ConfigService = BundleConfigService()
    ) {
        self.defaults = defaults
        self.configService = configService
    }

    func load() throws -> AppRuntimeConfig {
        let bundledConfig = try configService.load()
        let overrides = overrides()

        let apiBaseURL = try overrides.apiBaseURL.map {
            try configService.urlValue($0, key: "API_BASE_URL")
        } ?? bundledConfig.apiBaseURL

        let oidcIssuer = try overrides.oidcIssuer.map {
            try configService.urlValue($0, key: "OIDC_ISSUER")
        } ?? bundledConfig.oidcIssuer

        return AppRuntimeConfig(
            apiBaseURL: apiBaseURL,
            oidcIssuer: oidcIssuer,
            oidcClientID: bundledConfig.oidcClientID,
            oidcScopes: bundledConfig.oidcScopes,
            callbackScheme: bundledConfig.callbackScheme
        )
    }

    func overrides() -> RuntimeEnvironmentOverrides {
        RuntimeEnvironmentOverrides(
            apiBaseURL: trimmedValue(forKey: apiBaseURLKey),
            oidcIssuer: trimmedValue(forKey: oidcIssuerKey)
        )
    }

    func setOverrides(apiBaseURL: String, oidcIssuer: String) throws {
        _ = try configService.urlValue(apiBaseURL, key: "API_BASE_URL")
        _ = try configService.urlValue(oidcIssuer, key: "OIDC_ISSUER")

        defaults.set(apiBaseURL.trimmingCharacters(in: .whitespacesAndNewlines), forKey: apiBaseURLKey)
        defaults.set(oidcIssuer.trimmingCharacters(in: .whitespacesAndNewlines), forKey: oidcIssuerKey)
    }

    func clearOverrides() {
        defaults.removeObject(forKey: apiBaseURLKey)
        defaults.removeObject(forKey: oidcIssuerKey)
    }

    private func trimmedValue(forKey key: String) -> String? {
        guard let rawValue = defaults.string(forKey: key)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !rawValue.isEmpty else {
            return nil
        }
        return rawValue
    }
}
