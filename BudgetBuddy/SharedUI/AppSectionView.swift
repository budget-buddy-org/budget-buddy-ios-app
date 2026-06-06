import SwiftUI
import FactoryKit

struct AppSectionView: View {
    let section: RootCoordinator.AppSection

    var body: some View {
        switch section {
        case .dashboard:
            DashboardRootView()
        case .transactions:
            TransactionsRootView()
        case .categories:
            CategoriesRootView()
        case .charts:
            ChartsRootView()
        case .settings:
            SettingsRootView()
        case .search:
            // Search is normally hosted directly by the bottom search tab; this keeps the
            // section router total in case it is ever routed through here.
            TransactionSearchView()
        }
    }
}

#Preview("Dashboard") {
    let _ = Container.registerMocks()
    NavigationStack { AppSectionView(section: .dashboard) }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}

#Preview("Transactions") {
    let _ = Container.registerMocks()
    NavigationStack { AppSectionView(section: .transactions) }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}

#Preview("Categories") {
    let _ = Container.registerMocks()
    NavigationStack { AppSectionView(section: .categories) }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}

#Preview("Settings") {
    NavigationStack { AppSectionView(section: .settings) }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}
