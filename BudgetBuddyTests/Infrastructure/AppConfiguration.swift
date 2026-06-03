import Foundation
@testable import BudgetBuddy

struct StubConfigService: ConfigService {
    let config: AppRuntimeConfig

    func load() throws -> AppRuntimeConfig {
        config
    }
}

struct StubBootstrapper: AppBootstrapping {
    let config: AppRuntimeConfig
    let initialAuthState: AuthState

    func bootstrap() async throws -> AppDependencies {
        AppDependencies.bootstrap(config: config, initialAuthState: initialAuthState)
    }
}

final class StubRuntimeEnvironmentStore: RuntimeEnvironmentStore, @unchecked Sendable {
    private(set) var currentConfig: AppRuntimeConfig
    private(set) var currentOverrides: RuntimeEnvironmentOverrides = .empty

    init(config: AppRuntimeConfig) {
        self.currentConfig = config
    }

    func load() throws -> AppRuntimeConfig {
        currentConfig
    }

    func overrides() -> RuntimeEnvironmentOverrides {
        currentOverrides
    }

    func setOverrides(apiBaseURL: String, oidcIssuer: String) throws {
        currentOverrides = RuntimeEnvironmentOverrides(apiBaseURL: apiBaseURL, oidcIssuer: oidcIssuer)
        currentConfig = AppRuntimeConfig(
            apiBaseURL: URL(string: apiBaseURL)!,
            oidcIssuer: URL(string: oidcIssuer)!,
            oidcClientID: currentConfig.oidcClientID,
            oidcScopes: currentConfig.oidcScopes,
            callbackScheme: currentConfig.callbackScheme
        )
    }

    func clearOverrides() {
        currentOverrides = .empty
        currentConfig = .localhost
    }
}

extension AppRuntimeConfig {
    static let localhost = AppRuntimeConfig(
        apiBaseURL: URL(string: "http://localhost")!,
        oidcIssuer: URL(string: "http://localhost:8085")!,
        oidcClientID: "budget-buddy-native",
        oidcScopes: "openid profile email offline_access",
        callbackScheme: "budgetbuddy"
    )
}
