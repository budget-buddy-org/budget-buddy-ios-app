import BudgetBuddySharedUI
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

    // MARK: - Chart series

    struct CategorySlice: Identifiable {
        let id: String
        let name: String
        let total: Int64
        let color: Color
    }

    struct MonthlyIncomeExpense: Identifiable {
        /// Identity is the month bucket itself: stable and unique across recomputes, so
        /// Swift Charts can match marks old→new and animate between states instead of
        /// rebuilding everything when a fresh `UUID()` would change every id.
        var id: Date { month }
        let month: Date
        let income: Int64
        let expense: Int64
    }

    struct NetBalancePoint: Identifiable {
        /// One point per transaction, so identity is the source transaction's id —
        /// stable across recomputes and unique even when two transactions share a
        /// `date` (which keying by `date` would not be).
        let id: UUID
        let date: Date
        let cumulativeNet: Int64
    }

    struct DailySpending: Identifiable {
        var id: Date { day }
        let day: Date
        let expense: Int64
    }

    struct BudgetProgressItem: Identifiable {
        let id: UUID
        let name: String
        let budgetAmount: Int64
        let spentAmount: Int64
        let color: Color

        var utilizationRatio: Double {
            guard budgetAmount > 0 else { return 0 }
            return Double(spentAmount) / Double(budgetAmount)
        }
    }

    // MARK: - State

    private(set) var state: ViewState = .idle
    var selectedRange: TimeRange = .thisMonth {
        didSet { guard oldValue != selectedRange else { return }; Task { await load() } }
    }
    /// When set, data is loaded for this specific calendar month instead of `selectedRange`.
    var selectedMonth: Date? {
        didSet { guard oldValue != selectedMonth else { return }; Task { await load() } }
    }

    private var effectiveInterval: DateInterval? {
        if let month = selectedMonth {
            calendar.dateInterval(of: .month, for: month)
        } else {
            selectedRange.interval(calendar: calendar)
        }
    }

    var selectedCurrency: String? {
        didSet { guard oldValue != selectedCurrency else { return }; recompute() }
    }

    private(set) var availableCurrencies: [String] = []

    private(set) var categoryBreakdown: [CategorySlice] = []
    private(set) var monthlyIncomeExpense: [MonthlyIncomeExpense] = []
    private(set) var netBalanceSeries: [NetBalancePoint] = []
    private(set) var dailySpending: [DailySpending] = []
    private(set) var budgetProgress: [BudgetProgressItem] = []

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
    private let userPreferencesStore: UserPreferencesStore
    private let calendar: Calendar

    /// All transactions loaded for the current range (across currencies).
    private var loadedTransactions: [Transaction] = []
    private var categoryNames: [UUID: String] = [:]
    private var categoryBudgets: [UUID: Int64] = [:]

    init(
        transactionsRepository: TransactionsRepository? = nil,
        categoriesRepository: CategoriesRepository? = nil,
        userPreferencesStore: UserPreferencesStore? = nil,
        calendar: Calendar = .current
    ) {
        self.transactionsRepository = transactionsRepository ?? Container.shared.transactionsRepository()
        self.categoriesRepository = categoriesRepository ?? Container.shared.categoriesRepository()
        self.userPreferencesStore = userPreferencesStore ?? Container.shared.userPreferencesStore()
        self.calendar = calendar
    }

    func loadIfNeeded() async {
        if case .idle = state { await load() }
    }

    // MARK: - Month navigation

    /// The single calendar month currently displayed, or `nil` when a multi-month
    /// preset range (3M/6M/Year/All) is active.
    var displayedMonth: Date? {
        if let selectedMonth {
            return calendar.dateInterval(of: .month, for: selectedMonth)?.start
        }
        switch selectedRange {
        case .thisMonth:
            return calendar.dateInterval(of: .month, for: .now)?.start
        case .lastMonth:
            guard let lastMonth = calendar.date(byAdding: .month, value: -1, to: .now) else { return nil }
            return calendar.dateInterval(of: .month, for: lastMonth)?.start
        default:
            return nil
        }
    }

    var isMonthSelection: Bool { displayedMonth != nil }

    var currentMonthStart: Date {
        calendar.dateInterval(of: .month, for: .now)?.start ?? calendar.startOfDay(for: .now)
    }

    var isViewingCurrentMonth: Bool {
        isMonthSelection && displayedMonth == currentMonthStart
    }

    /// Stable period key used to trigger haptic feedback on month change.
    var periodKey: String {
        if let month = selectedMonth {
            let comps = calendar.dateComponents([.year, .month], from: month)
            return "month_\(comps.year ?? 0)_\(comps.month ?? 0)"
        }
        return selectedRange.rawValue
    }

    var canGoToPreviousMonth: Bool { isMonthSelection }

    var canGoToNextMonth: Bool {
        guard let month = displayedMonth else { return false }
        return month < currentMonthStart
    }

    @ObservationIgnored private var navigatorMonthsCache: [NavigatorMonth] = []
    @ObservationIgnored private var navigatorMonthsCacheKey = ""

    var navigatorMonths: [NavigatorMonth] {
        let current = currentMonthStart
        var lower = calendar.date(byAdding: .month, value: -35, to: current) ?? current
        var upper = current
        if let selected = displayedMonth {
            if selected < lower { lower = selected }
            if selected > upper { upper = selected }
        }

        let key = "\(Int(lower.timeIntervalSinceReferenceDate))-\(Int(upper.timeIntervalSinceReferenceDate))"
        if key == navigatorMonthsCacheKey { return navigatorMonthsCache }

        var months: [NavigatorMonth] = []
        var cursor = lower
        while cursor <= upper {
            months.append(NavigatorMonth(
                id: cursor,
                shortLabel: cursor.formatted(.dateTime.month(.abbreviated)),
                fullLabel: cursor.formatted(.dateTime.month(.wide).year()),
                isFuture: cursor > current
            ))
            guard let next = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
            cursor = next
        }

        navigatorMonthsCache = months
        navigatorMonthsCacheKey = key
        return months
    }

    func selectMonth(_ month: Date) {
        selectedMonth = calendar.dateInterval(of: .month, for: month)?.start ?? month
    }

    func goToThisMonth() {
        if selectedRange != .thisMonth { selectedRange = .thisMonth }
        selectedMonth = nil
    }

    func goToPreviousMonth() { stepMonth(by: -1) }

    func goToNextMonth() {
        guard canGoToNextMonth else { return }
        stepMonth(by: 1)
    }

    private func stepMonth(by delta: Int) {
        let base = displayedMonth ?? calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        guard let stepped = calendar.date(byAdding: .month, value: delta, to: base) else { return }
        selectedMonth = calendar.dateInterval(of: .month, for: stepped)?.start ?? stepped
    }

    func load() async {
        // Pin the selection before any suspension so results from a superseded
        // load are discarded rather than overwriting the current period's data.
        let snapshotRange = selectedRange
        let snapshotMonth = selectedMonth
        let interval = snapshotMonth.map { calendar.dateInterval(of: .month, for: $0) }
                       ?? snapshotRange.interval(calendar: calendar)
        state = .loading
        do {
            async let categories = fetchAllCategories()
            let transactions = try await transactionsRepository.allTransactions(start: interval?.start, end: interval?.end)
            let fetchedCategories = try await categories
            guard selectedRange == snapshotRange, selectedMonth == snapshotMonth else { return }
            categoryNames = Dictionary(uniqueKeysWithValues: fetchedCategories.map { ($0.id, $0.name) })
            categoryBudgets = Dictionary(uniqueKeysWithValues: fetchedCategories.compactMap { cat in
                guard let budget = cat.monthlyBudget else { return nil }
                return (cat.id, budget)
            })
            loadedTransactions = transactions

            availableCurrencies = Set(transactions.map(\.currency)).sorted()
            if selectedCurrency == nil || !(availableCurrencies.contains(selectedCurrency ?? "")) {
                let preferred = userPreferencesStore.preferences?.currency
                if let preferred, availableCurrencies.contains(preferred) {
                    selectedCurrency = preferred
                } else {
                    selectedCurrency = mostCommonCurrency(in: transactions) ?? availableCurrencies.first
                }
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
            budgetProgress = []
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

        // Budget progress (categories with a monthlyBudget set)
        budgetProgress = categoryBreakdown.compactMap { slice in
            guard let id = UUID(uuidString: slice.id),
                  let budget = categoryBudgets[id], budget > 0 else { return nil }
            return BudgetProgressItem(
                id: id, name: slice.name,
                budgetAmount: budget, spentAmount: slice.total,
                color: slice.color
            )
        }.sorted { $0.utilizationRatio > $1.utilizationRatio }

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
                return NetBalancePoint(id: txn.id, date: txn.date, cumulativeNet: cumulative)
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
        CurrencyResolver.dominant(in: transactions)
    }

    // MARK: - Fetching

    private func fetchAllCategories() async throws -> [Category] {
        try await categoriesRepository.fetchAll()
    }
}
