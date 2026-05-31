import Foundation
import SwiftUI
import FactoryKit
import BudgetBuddyContracts

// SwiftUI also declares `Transaction`, so disambiguate the contracts models.
private typealias Transaction = BudgetBuddyContracts.Transaction
private typealias Category = BudgetBuddyContracts.Category

@MainActor
@Observable
final class ChartsFeatureModel {
    enum ViewState {
        case idle
        case loading
        case loaded
        case empty
        case error(AppError)
    }

    enum TimeRange: String, CaseIterable, Identifiable {
        case thisMonth
        case lastMonth
        case threeMonths
        case sixMonths
        case year
        case all

        var id: String { rawValue }

        var title: String {
            switch self {
            case .thisMonth: return "This Month"
            case .lastMonth: return "Last Month"
            case .threeMonths: return "3M"
            case .sixMonths: return "6M"
            case .year: return "Year"
            case .all: return "All"
            }
        }

        /// Date interval for the range, or `nil` for "all time".
        func interval(now: Date = .now, calendar: Calendar = .current) -> DateInterval? {
            switch self {
            case .all:
                return nil
            case .thisMonth:
                return calendar.dateInterval(of: .month, for: now)
            case .lastMonth:
                guard let lastMonth = calendar.date(byAdding: .month, value: -1, to: now) else { return nil }
                return calendar.dateInterval(of: .month, for: lastMonth)
            case .threeMonths:
                return Self.trailingInterval(months: 3, now: now, calendar: calendar)
            case .sixMonths:
                return Self.trailingInterval(months: 6, now: now, calendar: calendar)
            case .year:
                return Self.trailingInterval(months: 12, now: now, calendar: calendar)
            }
        }

        private static func trailingInterval(months: Int, now: Date, calendar: Calendar) -> DateInterval? {
            guard let end = calendar.dateInterval(of: .month, for: now)?.end,
                  let startMonth = calendar.date(byAdding: .month, value: -(months - 1), to: now),
                  let start = calendar.dateInterval(of: .month, for: startMonth)?.start else {
                return nil
            }
            return DateInterval(start: start, end: end)
        }
    }

    // MARK: - Chart series

    struct CategorySlice: Identifiable {
        let id: String
        let name: String
        let total: Int64
        let color: Color
    }

    struct MonthlyIncomeExpense: Identifiable {
        let id = UUID()
        let month: Date
        let income: Int64
        let expense: Int64
    }

    struct NetBalancePoint: Identifiable {
        let id = UUID()
        let date: Date
        let cumulativeNet: Int64
    }

    struct DailySpending: Identifiable {
        let id = UUID()
        let day: Date
        let expense: Int64
    }

    // MARK: - State

    private(set) var state: ViewState = .idle
    var selectedRange: TimeRange = .thisMonth {
        didSet { guard oldValue != selectedRange else { return }; Task { await load() } }
    }
    var selectedCurrency: String? {
        didSet { guard oldValue != selectedCurrency else { return }; recompute() }
    }

    private(set) var availableCurrencies: [String] = []

    private(set) var categoryBreakdown: [CategorySlice] = []
    private(set) var monthlyIncomeExpense: [MonthlyIncomeExpense] = []
    private(set) var netBalanceSeries: [NetBalancePoint] = []
    private(set) var dailySpending: [DailySpending] = []

    private(set) var totalIncome: Int64 = 0
    private(set) var totalExpense: Int64 = 0
    var totalNet: Int64 { totalIncome - totalExpense }
    /// Savings rate = net / income, in 0...1. `nil` when there is no income.
    var savingsRate: Double? {
        guard totalIncome > 0 else { return nil }
        return Double(totalNet) / Double(totalIncome)
    }

    var displayCurrency: String { selectedCurrency ?? "USD" }

    // MARK: - Dependencies

    private let transactionsRepository: TransactionsRepository
    private let categoriesRepository: CategoriesRepository
    private let calendar: Calendar

    /// All transactions loaded for the current range (across currencies).
    private var loadedTransactions: [Transaction] = []
    private var categoryNames: [UUID: String] = [:]

    init(
        transactionsRepository: TransactionsRepository? = nil,
        categoriesRepository: CategoriesRepository? = nil,
        calendar: Calendar = .current
    ) {
        self.transactionsRepository = transactionsRepository ?? Container.shared.transactionsRepository()
        self.categoriesRepository = categoriesRepository ?? Container.shared.categoriesRepository()
        self.calendar = calendar
    }

    func loadIfNeeded() async {
        if case .idle = state { await load() }
    }

    func load() async {
        state = .loading
        do {
            async let categories = fetchAllCategories()
            let transactions = try await fetchAllTransactions(in: selectedRange.interval(calendar: calendar))
            categoryNames = Dictionary(uniqueKeysWithValues: (try await categories).map { ($0.id, $0.name) })
            loadedTransactions = transactions

            availableCurrencies = Set(transactions.map(\.currency)).sorted()
            if selectedCurrency == nil || !(availableCurrencies.contains(selectedCurrency ?? "")) {
                selectedCurrency = mostCommonCurrency(in: transactions) ?? availableCurrencies.first
            }
            recompute()
        } catch let error as AppError {
            state = .error(error)
        } catch {
            state = .error(.transport(error.localizedDescription))
        }
    }

    // MARK: - Aggregation

    private func recompute() {
        let currency = selectedCurrency
        // Never sum across currencies: aggregate only the selected currency.
        let txns = loadedTransactions.filter { currency == nil || $0.currency == currency }

        guard !txns.isEmpty else {
            categoryBreakdown = []
            monthlyIncomeExpense = []
            netBalanceSeries = []
            dailySpending = []
            totalIncome = 0
            totalExpense = 0
            state = .empty
            return
        }

        // Totals
        totalIncome = txns.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
        totalExpense = txns.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }

        // Category breakdown (expenses only)
        var expenseByCategory: [UUID?: Int64] = [:]
        for txn in txns where txn.type == .expense {
            expenseByCategory[txn.categoryId, default: 0] += txn.amount
        }
        categoryBreakdown = expenseByCategory
            .map { categoryId, total in
                CategorySlice(
                    id: categoryId?.uuidString ?? "uncategorized",
                    name: categoryId.flatMap { categoryNames[$0] } ?? "Uncategorized",
                    total: total,
                    color: CategoryColorPalette.color(for: categoryId)
                )
            }
            .sorted { $0.total > $1.total }

        // Monthly income vs expense
        var monthlyBuckets: [Date: (income: Int64, expense: Int64)] = [:]
        for txn in txns {
            let monthStart = calendar.dateInterval(of: .month, for: txn.date)?.start ?? txn.date
            var bucket = monthlyBuckets[monthStart] ?? (0, 0)
            switch txn.type {
            case .income: bucket.income += txn.amount
            case .expense: bucket.expense += txn.amount
            }
            monthlyBuckets[monthStart] = bucket
        }
        monthlyIncomeExpense = monthlyBuckets
            .map { MonthlyIncomeExpense(month: $0.key, income: $0.value.income, expense: $0.value.expense) }
            .sorted { $0.month < $1.month }

        // Net balance trend (cumulative over time)
        var cumulative: Int64 = 0
        netBalanceSeries = txns
            .sorted { $0.date < $1.date }
            .map { txn -> NetBalancePoint in
                cumulative += (txn.type == .income ? txn.amount : -txn.amount)
                return NetBalancePoint(date: txn.date, cumulativeNet: cumulative)
            }

        // Daily spending (expenses only)
        var dailyBuckets: [Date: Int64] = [:]
        for txn in txns where txn.type == .expense {
            let dayStart = calendar.startOfDay(for: txn.date)
            dailyBuckets[dayStart, default: 0] += txn.amount
        }
        dailySpending = dailyBuckets
            .map { DailySpending(day: $0.key, expense: $0.value) }
            .sorted { $0.day < $1.day }

        state = .loaded
    }

    private func mostCommonCurrency(in transactions: [Transaction]) -> String? {
        var counts: [String: Int] = [:]
        for txn in transactions { counts[txn.currency, default: 0] += 1 }
        return counts.max { $0.value < $1.value }?.key
    }

    // MARK: - Fetching (paginate like DashboardRepository)

    private func fetchAllTransactions(in interval: DateInterval?) async throws -> [Transaction] {
        var all: [Transaction] = []
        var page = 0
        let size = 200
        while true {
            let query = TransactionListQuery(
                page: page,
                size: size,
                start: interval?.start,
                end: interval?.end
            )
            let result = try await transactionsRepository.list(query: query)
            all.append(contentsOf: result.items)
            if result.items.count < size { break }
            page += 1
        }
        return all
    }

    private func fetchAllCategories() async throws -> [Category] {
        try await categoriesRepository.fetchAll()
    }
}
