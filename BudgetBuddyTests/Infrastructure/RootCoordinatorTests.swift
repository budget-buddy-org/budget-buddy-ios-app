import Foundation
import BudgetBuddyContracts
import BudgetBuddyShared
import Testing
@testable import BudgetBuddy

@MainActor
@Suite("RootCoordinator")
struct RootCoordinatorTests {

    @Test("maps signed-out bootstrap state correctly")
    func mapsSignedOutBootstrapState() async throws {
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

    @Test("applying runtime environment overrides signs out and updates effective config")
    func applyingOverridesSignsOutAndUpdatesConfig() async throws {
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

    @Test("filtered transactions deep link stages filters and selects transactions")
    func filteredTransactionsDeepLinkStagesFilters() async {
        let coordinator = RootCoordinator(
            bootstrapper: StubBootstrapper(config: .localhost, initialAuthState: .signedIn),
            authCoordinator: SpyAuthCoordinator(),
            runtimeEnvironmentStore: StubRuntimeEnvironmentStore(config: .localhost),
            categoriesRepository: StubCategoriesRepository(),
            transactionsRepository: StubTransactionsRepository(),
            appIntentHandoffStore: StubAppIntentHandoffStore(),
            connectivityMonitor: StubConnectivityMonitor()
        )

        let categoryId = UUID()
        coordinator.handle(.filteredTransactions(.init(
            categoryId: categoryId,
            timeRange: .threeMonths,
            type: .income
        )))

        #expect(coordinator.selectedSection == .transactions)
        let filters = coordinator.consumePendingTransactionsFilters()
        #expect(filters?.categoryId == categoryId)
        #expect(filters?.type == .income)
        #expect(filters?.start != nil)
        #expect(filters?.end != nil)
    }

    @Test("prefilled add-transaction deep link stages draft and selects transactions")
    func prefilledAddTransactionStagesDraft() async {
        let coordinator = RootCoordinator(
            bootstrapper: StubBootstrapper(config: .localhost, initialAuthState: .signedIn),
            authCoordinator: SpyAuthCoordinator(),
            runtimeEnvironmentStore: StubRuntimeEnvironmentStore(config: .localhost),
            categoriesRepository: StubCategoriesRepository(),
            transactionsRepository: StubTransactionsRepository(),
            appIntentHandoffStore: StubAppIntentHandoffStore(),
            connectivityMonitor: StubConnectivityMonitor()
        )

        let prefill = AddTransactionPrefill(
            categoryId: UUID(),
            amountMinorUnits: 2500,
            type: .expense,
            currency: "USD",
            date: Date(timeIntervalSince1970: 1_700_000_000),
            note: "Coffee"
        )
        coordinator.handle(.prefilledAddTransaction(prefill))

        #expect(coordinator.selectedSection == .transactions)
        #expect(coordinator.consumePendingAddTransactionPrefill() == prefill)
    }

    @Test("consuming staged app-intent handoff clears the store")
    func consumesStagedAppIntentHandoff() async {
        let authCoordinator = SpyAuthCoordinator()
        try? await authCoordinator.signIn()
        let handoffStore = StubAppIntentHandoffStore()
        handoffStore.handoff = .openDashboard(range: .year)

        let coordinator = RootCoordinator(
            bootstrapper: StubBootstrapper(config: .localhost, initialAuthState: .signedIn),
            authCoordinator: authCoordinator,
            runtimeEnvironmentStore: StubRuntimeEnvironmentStore(config: .localhost),
            categoriesRepository: StubCategoriesRepository(),
            transactionsRepository: StubTransactionsRepository(),
            appIntentHandoffStore: handoffStore,
            connectivityMonitor: StubConnectivityMonitor()
        )

        await coordinator.start()
        coordinator.consumeStagedAppIntentHandoffIfNeeded()

        #expect(coordinator.selectedSection == .dashboard)
        #expect(coordinator.consumePendingDashboardRange() == .year)
        #expect(handoffStore.handoff == nil)
    }

    @Test("consuming staged add-transaction handoff opens transactions editor")
    func consumesStagedAddTransactionHandoff() async {
        let authCoordinator = SpyAuthCoordinator()
        try? await authCoordinator.signIn()
        let handoffStore = StubAppIntentHandoffStore()
        handoffStore.handoff = .addTransaction(AddTransactionPrefill())

        let coordinator = RootCoordinator(
            bootstrapper: StubBootstrapper(config: .localhost, initialAuthState: .signedIn),
            authCoordinator: authCoordinator,
            runtimeEnvironmentStore: StubRuntimeEnvironmentStore(config: .localhost),
            categoriesRepository: StubCategoriesRepository(),
            transactionsRepository: StubTransactionsRepository(),
            appIntentHandoffStore: handoffStore,
            connectivityMonitor: StubConnectivityMonitor()
        )

        await coordinator.start()
        coordinator.consumeStagedAppIntentHandoffIfNeeded()

        #expect(coordinator.selectedSection == .transactions)
        #expect(coordinator.consumePendingAddTransaction())
        #expect(coordinator.consumePendingAddTransactionPrefill() == nil)
        #expect(handoffStore.handoff == nil)
    }
}
