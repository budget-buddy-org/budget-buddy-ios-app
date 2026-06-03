import BudgetBuddyContracts
import Foundation
import Testing
@testable import BudgetBuddy

@Suite("TransactionDay.net")
struct TransactionDayNetTests {

    private let categoryId = UUID()

    @Test("net is negative for expense-only days")
    func netNegativeForExpenses() {
        let day = makeDay(transactions: [
            makeTransaction(amount: 1000, type: .expense),
            makeTransaction(amount: 500, type: .expense),
        ])
        #expect(day.net == -1500)
    }

    @Test("net is positive for income-only days")
    func netPositiveForIncome() {
        let day = makeDay(transactions: [
            makeTransaction(amount: 5000, type: .income),
            makeTransaction(amount: 2500, type: .income),
        ])
        #expect(day.net == 7500)
    }

    @Test("net combines income and expenses correctly")
    func netMixed() {
        let day = makeDay(transactions: [
            makeTransaction(amount: 10000, type: .income),
            makeTransaction(amount: 3000, type: .expense),
        ])
        #expect(day.net == 7000)
    }

    @Test("net is zero for an empty transaction list")
    func netEmpty() {
        let day = makeDay(transactions: [])
        #expect(day.net == 0)
    }

    @Test("net handles a single transaction correctly", arguments: [
        (Int64(999), TransactionType.expense, Int64(-999)),
        (Int64(1), TransactionType.income, Int64(1)),
    ])
    func netSingleTransaction(amount: Int64, type: TransactionType, expected: Int64) {
        let day = makeDay(transactions: [makeTransaction(amount: amount, type: type)])
        #expect(day.net == expected)
    }

    // MARK: - Helpers

    private func makeDay(transactions: [Transaction]) -> TransactionsFeatureModel.TransactionDay {
        TransactionsFeatureModel.TransactionDay(id: .now, transactions: transactions)
    }

    private func makeTransaction(amount: Int64, type: TransactionType, currency: String = "USD") -> Transaction {
        Transaction(id: UUID(), categoryId: categoryId, amount: amount, type: type, currency: currency, date: .now)
    }
}

@Suite("TransactionDay.currency")
struct TransactionDayCurrencyTests {

    private let categoryId = UUID()

    @Test("returns the shared currency when all transactions use the same currency")
    func singleCurrencyReturnsIt() {
        let day = makeDay(currencies: ["EUR", "EUR", "EUR"])
        #expect(day.currency == "EUR")
    }

    @Test("returns nil when transactions mix currencies")
    func mixedCurrenciesReturnsNil() {
        let day = makeDay(currencies: ["USD", "EUR"])
        #expect(day.currency == nil)
    }

    @Test("returns nil for an empty transaction list")
    func emptyCurrencyReturnsNil() {
        let day = TransactionsFeatureModel.TransactionDay(id: .now, transactions: [])
        #expect(day.currency == nil)
    }

    @Test("returns the currency for a single transaction")
    func singleTransactionCurrency() {
        let day = makeDay(currencies: ["GBP"])
        #expect(day.currency == "GBP")
    }

    // MARK: - Helpers

    private func makeDay(currencies: [String]) -> TransactionsFeatureModel.TransactionDay {
        let transactions = currencies.map { currency in
            Transaction(id: UUID(), categoryId: categoryId, amount: 100, type: .expense, currency: currency, date: .now)
        }
        return TransactionsFeatureModel.TransactionDay(id: .now, transactions: transactions)
    }
}
