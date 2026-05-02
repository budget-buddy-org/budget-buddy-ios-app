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
