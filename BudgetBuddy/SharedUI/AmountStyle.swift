import SwiftUI
import BudgetBuddyContracts

/// Centralized color rule for monetary amounts across the app.
///
/// The rule, applied everywhere amounts are shown (Transactions, Dashboard, Charts):
/// - **Income** amounts are green.
/// - **Expense** amounts are neutral (`.primary`), keeping long lists calm.
/// - **Red** is reserved exclusively for net-negative totals.
enum AmountStyle {

    /// Foreground color for a single transaction or category amount of the given type.
    static func color(for type: TransactionType) -> Color {
        type == .income ? .green : .primary
    }

    /// Foreground color for a signed net total: red when negative, otherwise green.
    static func netColor(_ value: Int64) -> Color {
        value < 0 ? .red : .green
    }
}
