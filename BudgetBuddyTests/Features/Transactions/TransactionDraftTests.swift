import BudgetBuddyContracts
import Foundation
import Testing
@testable import BudgetBuddy

@Suite("TransactionDraft")
struct TransactionDraftTests {

    @Test("default draft uses expense type and USD currency with nil amount and category")
    func defaultValues() {
        let draft = TransactionDraft()
        #expect(draft.type == .expense)
        #expect(draft.currency == "USD")
        #expect(draft.categoryId == nil)
        #expect(draft.amountMinorUnits == nil)
        #expect(draft.description == "")
    }

    @Test("init(transaction:) preserves all fields from the source transaction")
    func initFromTransactionPreservesFields() throws {
        let categoryId = UUID()
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let transaction = Transaction(
            id: UUID(),
            categoryId: categoryId,
            amount: 9999,
            type: .income,
            currency: "EUR",
            date: date,
            description: "Salary"
        )

        let draft = TransactionDraft(transaction: transaction)

        #expect(draft.categoryId == categoryId)
        #expect(draft.amountMinorUnits == 9999)
        #expect(draft.type == .income)
        #expect(draft.currency == "EUR")
        #expect(draft.date == date)
        #expect(draft.description == "Salary")
    }

    @Test("init(transaction:) maps nil description to an empty string")
    func initFromTransactionNilDescription() {
        let transaction = Transaction(
            id: UUID(),
            categoryId: UUID(),
            amount: 100,
            type: .expense,
            currency: "USD",
            date: .now,
            description: nil
        )
        let draft = TransactionDraft(transaction: transaction)
        #expect(draft.description == "")
    }

    @Test("two drafts with the same values are equal")
    func draftEquality() {
        let id = UUID()
        let date = Date(timeIntervalSince1970: 1_000_000)
        let a = TransactionDraft(categoryId: id, amountMinorUnits: 500, type: .expense, currency: "USD", date: date, description: "X")
        let b = TransactionDraft(categoryId: id, amountMinorUnits: 500, type: .expense, currency: "USD", date: date, description: "X")
        #expect(a == b)
    }
}
