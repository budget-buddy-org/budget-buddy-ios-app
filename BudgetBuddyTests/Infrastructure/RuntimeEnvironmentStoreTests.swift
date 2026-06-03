import Foundation
import Testing
@testable import BudgetBuddy

@Suite("UserDefaultsRuntimeEnvironmentStore")
struct RuntimeEnvironmentStoreTests {

    @Test("uses bundled defaults when no overrides exist")
    func usesBundledDefaultsWhenNoOverridesExist() throws {
        let store = makeStore()
        let config = try store.load()
        #expect(config == .localhost)
    }

    @Test("applies stored overrides without changing OIDC client settings")
    func appliesOverridesWithoutChangingOIDCClientSettings() throws {
        let store = makeStore()

        try store.setOverrides(
            apiBaseURL: "http://192.168.1.50",
            oidcIssuer: "http://192.168.1.50:8085"
        )

        let config = try store.load()

        #expect(config.apiBaseURL == URL(string: "http://192.168.1.50")!)
        #expect(config.oidcIssuer == URL(string: "http://192.168.1.50:8085")!)
        #expect(config.oidcClientID == AppRuntimeConfig.localhost.oidcClientID)
        #expect(config.oidcScopes == AppRuntimeConfig.localhost.oidcScopes)
        #expect(config.callbackScheme == AppRuntimeConfig.localhost.callbackScheme)
    }

    @Test("rejects invalid override URLs and leaves overrides empty")
    func rejectsInvalidOverrideURLs() throws {
        let store = makeStore()

        #expect(throws: ConfigServiceError.self) {
            try store.setOverrides(apiBaseURL: "not a url", oidcIssuer: "http://192.168.1.50:8085")
        }

        #expect(store.overrides() == .empty)
    }

    // MARK: - Helpers

    private func makeStore() -> UserDefaultsRuntimeEnvironmentStore {
        let defaults = UserDefaults(suiteName: "RuntimeEnvironmentStoreTests.\(UUID().uuidString)")!
        return UserDefaultsRuntimeEnvironmentStore(
            defaults: defaults,
            configService: StubConfigService(config: .localhost)
        )
    }
}
