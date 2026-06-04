import BudgetBuddyContracts
import Foundation
import Testing
@testable import BudgetBuddy

@Suite("LiveDashboardRepository aggregation")
struct DashboardSummaryTests {

    private let groceriesId = UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000001")!
    private let transportId = UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000002")!

    // MARK: - Totals

    @Test("empty transaction list produces zero totals and empty breakdowns")
    func emptyTransactions() async throws {
        let summary = try await makeRepository(transactions: []).fetchSummary(in: nil)
        #expect(summary.totalExpense == 0)
        #expect(summary.totalIncome == 0)
        #expect(summary.breakdowns.isEmpty)
        #expect(summary.recentTransactions.isEmpty)
    }

    @Test("expense-only transactions populate totalExpense and leave totalIncome at zero")
    func expenseOnlyTotals() async throws {
        let txns = [
            makeTransaction(amount: 1000, type: .expense, currency: "USD", categoryId: groceriesId),
            makeTransaction(amount: 500, type: .expense, currency: "USD", categoryId: groceriesId),
        ]
        let summary = try await makeRepository(transactions: txns).fetchSummary(in: nil)
        #expect(summary.totalExpense == 1500)
        #expect(summary.totalIncome == 0)
    }

    @Test("income-only transactions populate totalIncome and leave totalExpense at zero")
    func incomeOnlyTotals() async throws {
        let txns = [
            makeTransaction(amount: 100_000, type: .income, currency: "USD", categoryId: groceriesId),
        ]
        let summary = try await makeRepository(transactions: txns).fetchSummary(in: nil)
        #expect(summary.totalIncome == 100_000)
        #expect(summary.totalExpense == 0)
    }

    @Test("mixed transactions aggregate income and expenses independently")
    func mixedAggregation() async throws {
        let txns = [
            makeTransaction(amount: 50_000, type: .income, currency: "USD", categoryId: groceriesId),
            makeTransaction(amount: 2000, type: .expense, currency: "USD", categoryId: groceriesId),
            makeTransaction(amount: 1500, type: .expense, currency: "USD", categoryId: transportId),
        ]
        let summary = try await makeRepository(transactions: txns).fetchSummary(in: nil)
        #expect(summary.totalIncome == 50_000)
        #expect(summary.totalExpense == 3500)
    }

    // MARK: - Currency selection

    @Test("selects the most frequently occurring currency across all transactions")
    func mostCommonCurrencySelected() async throws {
        let txns = [
            makeTransaction(amount: 100, type: .expense, currency: "USD", categoryId: groceriesId),
            makeTransaction(amount: 200, type: .expense, currency: "EUR", categoryId: groceriesId),
            makeTransaction(amount: 300, type: .expense, currency: "EUR", categoryId: transportId),
        ]
        let summary = try await makeRepository(transactions: txns).fetchSummary(in: nil)
        #expect(summary.currency == "EUR")
    }

    @Test("falls back to USD when no transactions are present")
    func fallbackCurrencyUSD() async throws {
        let summary = try await makeRepository(transactions: []).fetchSummary(in: nil)
        #expect(summary.currency == "USD")
    }

    // MARK: - Breakdowns

    @Test("category breakdowns are sorted by total expense descending")
    func breakdownsSortedByExpense() async throws {
        let txns = [
            makeTransaction(amount: 500, type: .expense, currency: "USD", categoryId: transportId),
            makeTransaction(amount: 2000, type: .expense, currency: "USD", categoryId: groceriesId),
        ]
        let categories = [
            BudgetBuddyContracts.Category(id: groceriesId, name: "Groceries"),
            BudgetBuddyContracts.Category(id: transportId, name: "Transport"),
        ]
        let summary = try await makeRepository(transactions: txns, categories: categories)
            .fetchSummary(in: nil)

        let expenses = summary.breakdowns.map(\.totalExpense)
        #expect(expenses == expenses.sorted(by: >))
        #expect(summary.breakdowns.first?.categoryId == groceriesId)
    }

    @Test("category name is resolved from the provided category list")
    func categoryNameResolved() async throws {
        let txns = [makeTransaction(amount: 100, type: .expense, currency: "USD", categoryId: groceriesId)]
        let categories = [BudgetBuddyContracts.Category(id: groceriesId, name: "Groceries")]
        let summary = try await makeRepository(transactions: txns, categories: categories)
            .fetchSummary(in: nil)

        let breakdown = try #require(summary.breakdowns.first)
        #expect(breakdown.categoryName == "Groceries")
    }

    @Test("unknown category ID produces an 'Unknown' placeholder name")
    func unknownCategoryFallback() async throws {
        let unknownId = UUID()
        let txns = [makeTransaction(amount: 100, type: .expense, currency: "USD", categoryId: unknownId)]
        let summary = try await makeRepository(transactions: txns, categories: [])
            .fetchSummary(in: nil)

        let breakdown = try #require(summary.breakdowns.first)
        #expect(breakdown.categoryName == "Unknown")
    }

    @Test("income is recorded in the breakdown alongside expenses")
    func breakdownTracksBothIncomeAndExpense() async throws {
        let txns = [
            makeTransaction(amount: 1000, type: .expense, currency: "USD", categoryId: groceriesId),
            makeTransaction(amount: 5000, type: .income, currency: "USD", categoryId: groceriesId),
        ]
        let summary = try await makeRepository(transactions: txns).fetchSummary(in: nil)

        let breakdown = try #require(summary.breakdowns.first { $0.categoryId == groceriesId })
        #expect(breakdown.totalExpense == 1000)
        #expect(breakdown.totalIncome == 5000)
    }

    // MARK: - Recent transactions

    @Test("recentTransactions contains at most 5 entries regardless of total count")
    func recentTransactionsLimit() async throws {
        let txns = (0..<10).map { i in
            makeTransaction(amount: Int64(100 * (i + 1)), type: .expense, currency: "USD", categoryId: groceriesId)
        }
        let summary = try await makeRepository(transactions: txns).fetchSummary(in: nil)
        #expect(summary.recentTransactions.count <= 5)
    }

    @Test("recentTransactions uses the category name when available")
    func recentTransactionCategoryName() async throws {
        let txns = [makeTransaction(amount: 100, type: .expense, currency: "USD", categoryId: groceriesId)]
        let categories = [BudgetBuddyContracts.Category(id: groceriesId, name: "Groceries")]
        let summary = try await makeRepository(transactions: txns, categories: categories)
            .fetchSummary(in: nil)

        let recent = try #require(summary.recentTransactions.first)
        #expect(recent.categoryName == "Groceries")
    }

    // MARK: - Interval

    @Test("summary preserves the requested interval")
    func intervalPreserved() async throws {
        let calendar = Calendar.current
        let march = try #require(
            calendar.date(from: DateComponents(year: 2025, month: 3, day: 15))
                .flatMap { calendar.dateInterval(of: .month, for: $0) }
        )
        let summary = try await makeRepository(transactions: []).fetchSummary(in: march)
        #expect(summary.interval == march)
    }

    // MARK: - Pagination

    @Test("aggregates transactions across every page, past the former 2000-item cap")
    func aggregatesAllPagesBeyondCap() async throws {
        let categoryId = UUID()
        let count = 2100 // past the old 10 × 200 = 2000 hard cap
        let txns = (0..<count).map { _ in
            makeTransaction(amount: 100, type: .expense, currency: "USD", categoryId: categoryId)
        }
        let repository = LiveDashboardRepository(
            transactionsRepository: PagingTransactionsRepository(transactions: txns),
            categoriesRepository: FixedCategoriesRepository(categories: [])
        )

        let summary = try await repository.fetchSummary(in: nil)

        // The old hard cap would have stopped summing at 200_000.
        #expect(summary.totalExpense == Int64(count) * 100)
    }

    // MARK: - Helpers

    private func makeRepository(
        transactions: [Transaction],
        categories: [BudgetBuddyContracts.Category] = []
    ) -> LiveDashboardRepository {
        LiveDashboardRepository(
            transactionsRepository: FixedTransactionsRepository(transactions: transactions),
            categoriesRepository: FixedCategoriesRepository(categories: categories)
        )
    }

    private func makeTransaction(
        amount: Int64,
        type: TransactionType,
        currency: String,
        categoryId: UUID
    ) -> Transaction {
        Transaction(id: UUID(), categoryId: categoryId, amount: amount, type: type, currency: currency, date: .now)
    }
}

