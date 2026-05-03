import SwiftUI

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
    NavigationStack { AppSectionView(section: .dashboard) }
        .environment(RootCoordinator())
}

#Preview("Transactions") {
    NavigationStack { AppSectionView(section: .transactions) }
        .environment(RootCoordinator())
}

#Preview("Categories") {
    NavigationStack { AppSectionView(section: .categories) }
        .environment(RootCoordinator())
}

#Preview("Settings") {
    NavigationStack { AppSectionView(section: .settings) }
        .environment(RootCoordinator())
}
