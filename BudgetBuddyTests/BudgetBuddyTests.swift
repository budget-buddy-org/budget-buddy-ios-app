import BudgetBuddyContracts
import Foundation
import Testing
@testable import BudgetBuddy

struct BudgetBuddyTests {
    @Test func runtimeEnvironmentStoreUsesBundledDefaultsWhenNoOverridesExist() throws {
        let defaults = UserDefaults(suiteName: "BudgetBuddyTests.\(UUID().uuidString)")!
        let store = UserDefaultsRuntimeEnvironmentStore(
            defaults: defaults,
            configService: StubConfigService(config: .localhost)
        )

        let config = try store.load()

        #expect(config == .localhost)
    }

    @Test func runtimeEnvironmentStoreAppliesStoredOverridesWithoutChangingOIDCClientSettings() throws {
        let defaults = UserDefaults(suiteName: "BudgetBuddyTests.\(UUID().uuidString)")!
        let store = UserDefaultsRuntimeEnvironmentStore(
            defaults: defaults,
            configService: StubConfigService(config: .localhost)
        )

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

    @Test func runtimeEnvironmentStoreRejectsInvalidOverrideURLs() throws {
        let defaults = UserDefaults(suiteName: "BudgetBuddyTests.\(UUID().uuidString)")!
        let store = UserDefaultsRuntimeEnvironmentStore(
            defaults: defaults,
            configService: StubConfigService(config: .localhost)
        )

        #expect(throws: ConfigServiceError.self) {
            try store.setOverrides(apiBaseURL: "not a url", oidcIssuer: "http://192.168.1.50:8085")
        }

        #expect(store.overrides() == .empty)
    }

    @MainActor
    @Test func rootCoordinatorMapsSignedOutBootstrapState() async throws {
        let coordinator = RootCoordinator(
            bootstrapper: StubBootstrapper(config: .localhost, initialAuthState: .signedOut)
        )

        #expect(coordinator.bootstrapPhase == .launching)
        #expect(coordinator.sessionState == .signedOut)
        #expect(coordinator.selectedSection == .dashboard)

        await coordinator.start()

        #expect(coordinator.bootstrapPhase == .ready)
        #expect(coordinator.dependencies?.runtimeConfig == .localhost)
        #expect(coordinator.sessionState == .signedOut)
    }

    @MainActor
    @Test func applyingRuntimeEnvironmentOverridesSignsOutAndUpdatesEffectiveConfig() async throws {
        let runtimeStore = StubRuntimeEnvironmentStore(config: .localhost)
        let authCoordinator = SpyAuthCoordinator()
        let coordinator = RootCoordinator(
            bootstrapper: StubBootstrapper(config: .localhost, initialAuthState: .signedIn),
            authCoordinator: authCoordinator,
            runtimeEnvironmentStore: runtimeStore,
            categoriesRepository: StubCategoriesRepository(),
            transactionsRepository: StubTransactionsRepository(),
            connectivityMonitor: StubConnectivityMonitor()
        )

        await coordinator.start()

        try await coordinator.applyRuntimeEnvironmentOverrides(
            apiBaseURL: "http://192.168.1.88",
            oidcIssuer: "http://192.168.1.88:8085"
        )

        #expect(coordinator.sessionState == .signedOut)
        #expect(coordinator.dependencies?.runtimeConfig.apiBaseURL == URL(string: "http://192.168.1.88")!)
        #expect(coordinator.dependencies?.runtimeConfig.oidcIssuer == URL(string: "http://192.168.1.88:8085")!)
        #expect(await authCoordinator.signOutCallCount == 1)
        #expect(await authCoordinator.lastConfiguredRuntimeConfig?.apiBaseURL == URL(string: "http://192.168.1.88")!)
    }
}

private struct StubConfigService: ConfigService {
    let config: AppRuntimeConfig

    func load() throws -> AppRuntimeConfig {
        config
    }
}

private struct StubBootstrapper: AppBootstrapping {
    let config: AppRuntimeConfig
    let initialAuthState: AuthState

    func bootstrap() async throws -> AppDependencies {
        AppDependencies.bootstrap(config: config, initialAuthState: initialAuthState)
    }
}

private final class StubRuntimeEnvironmentStore: RuntimeEnvironmentStore, @unchecked Sendable {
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

private actor SpyAuthCoordinator: AuthCoordinator {
    private(set) var state: AuthState = .signedOut
    private(set) var signOutCallCount = 0
    private(set) var lastConfiguredRuntimeConfig: AppRuntimeConfig?

    func configure(with config: AppRuntimeConfig) async {
        lastConfiguredRuntimeConfig = config
    }

    func restoreSession() async throws -> AuthState {
        state
    }

    func signIn() async throws {
        state = .signedIn
    }

    func signOut() async {
        signOutCallCount += 1
        state = .signedOut
    }

    func validAccessToken() async throws -> String? {
        nil
    }

    func handleUnauthorizedResponse() async -> Bool {
        false
    }
}

private struct StubCategoriesRepository: CategoriesRepository {
    func fetchFirstPage() async throws -> PaginatedCategories { .preview }
    func fetchPage(_ page: Int) async throws -> PaginatedCategories { .preview }
    func fetchAll() async throws -> [BudgetBuddyContracts.Category] { [] }
    func get(categoryId: UUID) async throws -> BudgetBuddyContracts.Category { .previewGroceries }
    func create(name: String, monthlyBudget _: Int64?) async throws -> BudgetBuddyContracts.Category { .previewGroceries }
    func update(categoryId: UUID, name: String, monthlyBudget _: Int64?) async throws -> BudgetBuddyContracts.Category { .previewGroceries }
    func delete(categoryId: UUID) async throws {}
}

private struct StubTransactionsRepository: TransactionsRepository {
    func list(query: TransactionListQuery) async throws -> PaginatedTransactions { .preview }
    func get(transactionID: UUID) async throws -> Transaction { .preview }
    func create(draft: TransactionDraft) async throws -> Transaction { .preview }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction { .preview }
    func delete(transactionID: UUID) async throws {}
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}

private final class StubConnectivityMonitor: ConnectivityMonitor, @unchecked Sendable {
    var isConnected: Bool = true
    func startMonitoring() {}
    func stopMonitoring() {}
}

private extension AppRuntimeConfig {
    static let localhost = AppRuntimeConfig(
        apiBaseURL: URL(string: "http://localhost")!,
        oidcIssuer: URL(string: "http://localhost:8085")!,
        oidcClientID: "budget-buddy-native",
        oidcScopes: "openid profile email offline_access",
        callbackScheme: "budgetbuddy"
    )
}
