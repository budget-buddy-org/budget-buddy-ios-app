import AppIntents
import SwiftData
import SwiftUI

@main
struct BudgetBuddyApp: App {
    init() {
        BudgetBuddyShortcutsProvider.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: ChartCardConfig.self)
    }
}
