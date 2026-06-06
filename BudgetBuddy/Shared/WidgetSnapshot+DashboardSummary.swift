import SwiftUI
import BudgetBuddyContracts
import BudgetBuddyShared

// Main-app-only extension: maps DashboardSummary (from BudgetBuddyContracts) to WidgetSnapshot.
// Not compiled into the widget extension target.
extension WidgetSnapshot {
    init(_ summary: DashboardSummary) {
        self.init(
            currency: summary.currency,
            totalIncome: summary.totalIncome,
            totalExpense: summary.totalExpense,
            recentTransactions: summary.recentTransactions.map { tx in
                RecentTx(
                    id: tx.id,
                    date: tx.date,
                    description: tx.description,
                    amount: tx.amount,
                    isExpense: tx.type == .expense,
                    categoryName: tx.categoryName,
                    currency: tx.currency
                )
            },
            updatedAt: Date()
        )
    }
}
