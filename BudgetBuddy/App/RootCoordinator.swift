import Foundation
import Observation

@MainActor
@Observable
final class RootCoordinator {
    enum BootstrapPhase: Equatable {
        case launching
        case ready
    }

    enum SessionState: Equatable {
        case unauthenticated
        case authenticated
    }

    enum AppSection: String, CaseIterable, Identifiable {
        case dashboard
        case transactions
        case categories
        case settings

        var id: String { rawValue }

        var title: String {
            switch self {
            case .dashboard:
                "Dashboard"
            case .transactions:
                "Transactions"
            case .categories:
                "Categories"
            case .settings:
                "Settings"
            }
        }

        var systemImage: String {
            switch self {
            case .dashboard:
                "chart.pie"
            case .transactions:
                "list.bullet.rectangle"
            case .categories:
                "tag"
            case .settings:
                "gearshape"
            }
        }
    }

    private let bootstrapper: AppBootstrapper

    private(set) var bootstrapPhase: BootstrapPhase = .launching
    private(set) var sessionState: SessionState = .unauthenticated
    private(set) var dependencies: AppDependencies?
    var selectedSection: AppSection = .dashboard

    init(bootstrapper: AppBootstrapper? = nil) {
        self.bootstrapper = bootstrapper ?? AppBootstrapper()
    }

    func start() async {
        guard bootstrapPhase == .launching else {
            return
        }

        dependencies = await bootstrapper.bootstrap()
        bootstrapPhase = .ready
    }

    func showAuthenticatedShell() {
        sessionState = .authenticated
    }

    func showUnauthenticatedFlow() {
        sessionState = .unauthenticated
    }
}
