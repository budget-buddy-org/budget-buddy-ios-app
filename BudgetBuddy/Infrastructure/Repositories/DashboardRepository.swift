import BudgetBuddyContracts
import Foundation
import OSLog

nonisolated struct DashboardSummary: Sendable {
    struct CategoryBreakdown: Sendable, Identifiable {
        var id: UUID { categoryId }
        let categoryId: UUID
        let categoryName: String
        let totalExpense: Int64
        let totalIncome: Int64
    }

    struct RecentTransaction: Sendable, Identifiable {
        let id: UUID
        let date: Date
        let description: String?
        let amount: Int64
        let type: TransactionType
        let currency: String
        let categoryName: String
    }

    let month: DateComponents
    let totalExpense: Int64
    let totalIncome: Int64
    let currency: String
    let breakdowns: [CategoryBreakdown]
    let recentTransactions: [RecentTransaction]
}

nonisolated protocol DashboardRepository: Sendable {
    func fetchSummary(year: Int, month: Int) async throws -> DashboardSummary
}

nonisolated struct LiveDashboardRepository: DashboardRepository {
    private let transactionsRepository: TransactionsRepository
    private let categoriesRepository: CategoriesRepository

    init(
        transactionsRepository: TransactionsRepository,
        categoriesRepository: CategoriesRepository
    ) {
        self.transactionsRepository = transactionsRepository
        self.categoriesRepository = categoriesRepository
    }

    func fetchSummary(year: Int, month: Int) async throws -> DashboardSummary {
        Logger.core.debug("dashboard.fetchSummary: year=\(year) month=\(month)")
        let calendar = Calendar.current
        guard
            let start = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
            let end = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: start)
        else {
            throw AppError.configuration("Invalid month.")
        }

        async let transactions = fetchAllTransactions(start: start, end: end)
        async let categories = categoriesRepository.fetchAll()
        let resolvedTransactions = try await transactions
        let resolvedCategories = try await categories
        Logger.core.debug("dashboard.fetchSummary: \(resolvedTransactions.count) transactions, \(resolvedCategories.count) categories")
        return buildSummary(
            transactions: resolvedTransactions,
            categories: resolvedCategories,
            month: DateComponents(year: year, month: month)
        )
    }

    private func fetchAllTransactions(start: Date, end: Date) async throws -> [Transaction] {
        var all: [Transaction] = []
        var page = 0

        while true {
            Logger.core.debug("dashboard.fetchAllTransactions: page=\(page), fetched \(all.count) so far")
            let result = try await transactionsRepository.list(query: TransactionListQuery(
                page: page,
                size: 200,
                start: start,
                end: end,
                sort: .desc
            ))
            all.append(contentsOf: result.items)
            if Int64(all.count) >= result.meta.total || result.items.isEmpty {
                return all
            }
            page += 1
        }
    }
}

private nonisolated func buildSummary(
    transactions: [Transaction],
    categories: [BudgetBuddyContracts.Category],
    month: DateComponents
) -> DashboardSummary {
    let categoryMap = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0.name) })

    var expenseByCategory: [UUID: Int64] = [:]
    var incomeByCategory: [UUID: Int64] = [:]
    var currencyCount: [String: Int] = [:]

    for tx in transactions {
        currencyCount[tx.currency, default: 0] += 1
        switch tx.type {
        case .expense:
            expenseByCategory[tx.categoryId, default: 0] += tx.amount
        case .income:
            incomeByCategory[tx.categoryId, default: 0] += tx.amount
        }
    }

    let currency = currencyCount.max(by: { $0.value < $1.value })?.key ?? "USD"

    let allCategoryIds = Set(expenseByCategory.keys).union(incomeByCategory.keys)
    let breakdowns = allCategoryIds
        .map { id in
            DashboardSummary.CategoryBreakdown(
                categoryId: id,
                categoryName: categoryMap[id] ?? "Unknown",
                totalExpense: expenseByCategory[id] ?? 0,
                totalIncome: incomeByCategory[id] ?? 0
            )
        }
        .sorted { $0.totalExpense > $1.totalExpense }

    let recentTransactions = transactions.prefix(5).map { tx in
        DashboardSummary.RecentTransaction(
            id: tx.id,
            date: tx.date,
            description: tx.description,
            amount: tx.amount,
            type: tx.type,
            currency: tx.currency,
            categoryName: categoryMap[tx.categoryId] ?? "Unknown"
        )
    }

    return DashboardSummary(
        month: month,
        totalExpense: expenseByCategory.values.reduce(0, +),
        totalIncome: incomeByCategory.values.reduce(0, +),
        currency: currency,
        breakdowns: breakdowns,
        recentTransactions: Array(recentTransactions)
    )
}
