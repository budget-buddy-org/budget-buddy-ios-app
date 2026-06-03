import Foundation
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
}
