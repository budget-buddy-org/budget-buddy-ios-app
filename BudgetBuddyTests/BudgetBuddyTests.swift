import Foundation
import Testing
@testable import BudgetBuddy

struct BudgetBuddyTests {
    @MainActor
    @Test func rootCoordinatorMapsSignedOutBootstrapState() async throws {
        let coordinator = RootCoordinator(
            bootstrapper: StubBootstrapper()
        )

        #expect(coordinator.bootstrapPhase == .launching)
        #expect(coordinator.sessionState == .signedOut)
        #expect(coordinator.selectedSection == .dashboard)

        await coordinator.start()

        #expect(coordinator.bootstrapPhase == .ready)
        #expect(coordinator.dependencies?.runtimeConfig.apiBaseURL == URL(string: "http://localhost:8080")!)
        #expect(coordinator.dependencies?.runtimeConfig.oidcClientID == "budget-buddy-native")
        #expect(coordinator.sessionState == .signedOut)
    }
}

private struct StubBootstrapper: AppBootstrapping {
    func bootstrap() async -> AppDependencies {
        AppDependencies.bootstrap(
            config: AppRuntimeConfig(
                apiBaseURL: URL(string: "http://localhost:8080")!,
                oidcIssuer: URL(string: "http://localhost:8080/realms/budget-buddy")!,
                oidcClientID: "budget-buddy-native",
                oidcScopes: "openid profile email offline_access",
                callbackScheme: "budgetbuddy"
            ),
            initialAuthState: .signedOut
        )
    }
}
