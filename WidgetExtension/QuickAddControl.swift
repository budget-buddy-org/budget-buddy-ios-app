import AppIntents
import BudgetBuddyShared
import SwiftUI
import WidgetKit

struct QuickAddControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: "org.BudgetBuddy.QuickAdd",
            provider: QuickAddControlProvider()
        ) { _ in
            ControlWidgetButton(action: OpenURLIntent(DeepLink.addTransaction.url)) {
                Label("Add Transaction", systemImage: "plus.circle")
            }
        }
        .displayName("Quick Add Transaction")
        .description("Open the Add Transaction sheet.")
    }
}

struct QuickAddControlProvider: ControlValueProvider {
    var previewValue: Bool { true }
    func currentValue() async throws -> Bool { true }
}
