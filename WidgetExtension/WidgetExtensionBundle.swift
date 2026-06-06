import WidgetKit
import SwiftUI

@main
struct WidgetExtensionBundle: WidgetBundle {
    var body: some Widget {
        MonthlyBalanceWidget()
        SpendingSummaryWidget()
        RecentTransactionsWidget()
        QuickAddControl()
    }
}
