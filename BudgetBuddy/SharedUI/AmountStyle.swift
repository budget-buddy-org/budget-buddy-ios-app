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

    /// SF Symbol conveying the direction of money flow for the given type:
    /// money in (income) points down-and-in, money out (expense) points up-and-out.
    /// Uses the direction-aware variants so the glyph mirrors correctly in RTL.
    static func directionIcon(for type: TransactionType) -> String {
        type == .income ? "arrow.down.backward" : "arrow.up.forward"
    }

    /// Foreground color for a signed net total: red when negative, otherwise green.
    static func netColor(_ value: Int64) -> Color {
        value < 0 ? .red : .green
    }
}
