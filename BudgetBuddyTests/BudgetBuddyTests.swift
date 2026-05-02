import Testing
@testable import BudgetBuddy

struct BudgetBuddyTests {
    @MainActor
    @Test func rootCoordinatorStartsUnauthenticatedAndSupportsShellSwitching() async throws {
        let coordinator = RootCoordinator()

        #expect(coordinator.bootstrapPhase == .launching)
        #expect(coordinator.sessionState == .unauthenticated)
        #expect(coordinator.selectedSection == .dashboard)

        await coordinator.start()

        #expect(coordinator.bootstrapPhase == .ready)
        #expect(coordinator.dependencies?.deploymentTargets.iOS == "26.2")
        #expect(coordinator.dependencies?.deploymentTargets.macOS == "15.7")

        coordinator.showAuthenticatedShell()
        #expect(coordinator.sessionState == .authenticated)

        coordinator.showUnauthenticatedFlow()
        #expect(coordinator.sessionState == .unauthenticated)
    }
}
