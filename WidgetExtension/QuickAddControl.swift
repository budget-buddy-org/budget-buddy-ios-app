import AppIntents
import BudgetBuddyShared
import SwiftUI
import WidgetKit

struct QuickAddControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(
            kind: "org.BudgetBuddy.QuickAdd",
            intent: QuickAddTransactionControlIntent.self
        ) { config in
            ControlWidgetButton(action: config) {
                Label("Add Transaction", systemImage: "plus.circle")
                    .controlWidgetActionHint("Open Add Transaction")
            }
        }
        .displayName("Quick Add Transaction")
        .description("Open the Add Transaction sheet.")
    }
}

struct QuickAddTransactionControlIntent: AppIntent, ControlConfigurationIntent {
    static var title: LocalizedStringResource = "Open Add Transaction"
    static var description = IntentDescription("Open BudgetBuddy to the Add Transaction editor.")

    static var openAppWhenRun = true
    static var isDiscoverable = true
    
    func perform() async throws -> some IntentResult {
        try AppGroupAppIntentHandoffStore().save(.addTransaction(AddTransactionPrefill()))
        return .result()
    }
}
