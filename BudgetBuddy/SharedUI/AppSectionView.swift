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
        case .settings:
            SettingsRootView()
        }
    }
}

#Preview("Dashboard") {
    let _ = Container.registerMocks()
    return NavigationStack { AppSectionView(section: .dashboard) }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}

#Preview("Transactions") {
    let _ = Container.registerMocks()
    return NavigationStack { AppSectionView(section: .transactions) }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}

#Preview("Categories") {
    let _ = Container.registerMocks()
    return NavigationStack { AppSectionView(section: .categories) }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}

#Preview("Settings") {
    NavigationStack { AppSectionView(section: .settings) }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}
