import BudgetBuddyContracts
import BudgetBuddyShared
import Foundation
import Testing
@testable import BudgetBuddy

@Suite("IntentSupport")
struct IntentSupportTests {
    @Test("amount conversion rounds to minor units")
    func amountConversion() {
        #expect(IntentAmountConversion.minorUnits(from: 12.34) == 1234)
        #expect(IntentAmountConversion.minorUnits(from: 0.01) == 1)
    }

    @Test("transaction kind maps to contract transaction type")
    func transactionKindMapping() {
        #expect(TransactionType(intentKind: .expense) == .expense)
        #expect(TransactionType(intentKind: .income) == .income)
        #expect(TransactionType(intentKind: nil) == nil)
    }

    @Test("balance summary formatter includes balance income and expense")
    func balanceSummaryFormatter() {
        let summary = DashboardSummary(
            interval: nil,
            totalExpense: 2500,
            totalIncome: 10000,
            currency: "USD",
            breakdowns: [],
            recentTransactions: []
        )

        let dialog = IntentBalanceSummaryFormatter.dialog(for: summary, range: .thisMonth)

        #expect(dialog.contains("This Month"))
        #expect(dialog.localizedCaseInsensitiveContains("balance"))
        #expect(dialog.localizedCaseInsensitiveContains("income"))
        #expect(dialog.localizedCaseInsensitiveContains("expense"))
    }

    @Test("intent error uses sign-in guidance for auth failures")
    func signInRequiredError() {
        #expect(BudgetBuddyIntentError.signInRequired.errorDescription == "Open BudgetBuddy and sign in to continue.")
    }
}
