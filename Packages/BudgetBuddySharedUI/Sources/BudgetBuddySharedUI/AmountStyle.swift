import SwiftUI
import BudgetBuddyContracts

/// Centralized color rules for monetary amounts across the app.
///
/// Three contexts, each with its own rule:
/// - **Rows / long lists** (`color(for:)`): income green, expense neutral
///   (`.primary`) — keeps dense lists calm and reserves red for emphasis.
/// - **Summary headlines** (`summaryColor(for:)`): income green, expense red —
///   high-emphasis totals on the Dashboard, matching the web app.
/// - **Signed net totals** (`netColor(_:)`): red when negative, otherwise green.
public enum AmountStyle {

    /// Foreground color for a single transaction or category amount in a row or
    /// list, where expenses stay neutral to keep dense lists calm.
    public static func color(for type: TransactionType) -> Color {
        type == .income ? .green : .primary
    }

    /// Foreground color for an income/expense headline in a summary, where both
    /// directions are emphasized: income green, expense red (web-app parity).
    public static func summaryColor(for type: TransactionType) -> Color {
        type == .income ? .green : .red
    }

    /// SF Symbol conveying the direction of money flow for the given type:
    /// money in (income) points down-and-in, money out (expense) points up-and-out.
    /// Uses the direction-aware variants so the glyph mirrors correctly in RTL.
    public static func directionIcon(for type: TransactionType) -> String {
        type == .income ? "arrow.down.backward" : "arrow.up.forward"
    }

    /// Foreground color for a signed net total: red when negative, otherwise green.
    public static func netColor(_ value: Int64) -> Color {
        value < 0 ? .red : .green
    }
}
