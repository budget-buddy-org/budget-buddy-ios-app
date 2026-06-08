import AppIntents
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
    }
}
