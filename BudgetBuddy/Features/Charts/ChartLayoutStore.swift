import Foundation
import SwiftData
import SwiftUI

// MARK: - ChartType

enum ChartType: String, CaseIterable, Identifiable {
    case monthlySpending
    case spendingByCategory
    case incomeVsExpense
    case netBalance
    case topCategories
    case dailySpending
    case budgetProgress
    case savingsRate

    var id: String { rawValue }

    var title: String {
        switch self {
        case .monthlySpending:    "Monthly Spending"
        case .spendingByCategory: "Spending by Category"
        case .incomeVsExpense:    "Income vs Expenses"
        case .netBalance:         "Net Balance Trend"
        case .topCategories:      "Top Categories"
        case .dailySpending:      "Daily Spending"
        case .budgetProgress:     "Budget Progress"
        case .savingsRate:        "Savings Rate"
        }
    }

    var systemImage: String {
        switch self {
        case .monthlySpending:    "chart.line.uptrend.xyaxis"
        case .spendingByCategory: "chart.pie.fill"
        case .incomeVsExpense:    "chart.bar.fill"
        case .netBalance:         "chart.xyaxis.line"
        case .topCategories:      "list.bullet.indent"
        case .dailySpending:      "calendar.badge.clock"
        case .budgetProgress:     "gauge.with.dots.needle.33percent"
        case .savingsRate:        "arrow.up.right.circle.fill"
        }
    }

    var description: String {
        switch self {
        case .monthlySpending:    "Track your total expenses month over month."
        case .spendingByCategory: "See how spending is distributed across categories."
        case .incomeVsExpense:    "Compare income and expenses side by side."
        case .netBalance:         "View your running cumulative net balance."
        case .topCategories:      "Rank your highest-spending categories."
        case .dailySpending:      "See daily expense patterns within the period."
        case .budgetProgress:     "Compare actual spend to your monthly category budgets."
        case .savingsRate:        "Track the percentage of income saved each month."
        }
    }

    var defaultSize: ChartSize {
        switch self {
        case .monthlySpending, .spendingByCategory: .large
        default: .medium
        }
    }

    var defaultVisible: Bool {
        switch self {
        case .monthlySpending, .spendingByCategory, .incomeVsExpense, .budgetProgress: true
        default: false
        }
    }

    // These charts control their own height based on data count
    var usesDynamicHeight: Bool {
        switch self {
        case .topCategories, .budgetProgress: true
        default: false
        }
    }
}

// MARK: - ChartSize

enum ChartSize: String, CaseIterable, Identifiable {
    case small, medium, large

    var id: String { rawValue }
    var label: String { rawValue.capitalized }

    var height: CGFloat {
        switch self {
        case .small:  160
        case .medium: 240
        case .large:  360
        }
    }

    var columnSpan: Int { self == .small ? 1 : 2 }
}

// MARK: - ChartLayoutStore

@MainActor
@Observable
final class ChartLayoutStore {
    @ObservationIgnored private var modelContext: ModelContext
    private(set) var cards: [ChartCardConfig] = []

    var visibleCards: [ChartCardConfig] { cards.filter(\.isVisible) }

    func config(for type: ChartType) -> ChartCardConfig? {
        cards.first { $0.type == type }
    }

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        load()
    }

    private func load() {
        let descriptor = FetchDescriptor<ChartCardConfig>(
            sortBy: [SortDescriptor(\.sortOrder)]
        )
        let fetched = (try? modelContext.fetch(descriptor)) ?? []

        if fetched.isEmpty {
            seedDefaults()
        } else {
            var merged = fetched
            for type in ChartType.allCases where !fetched.contains(where: { $0.type == type }) {
                let config = ChartCardConfig(
                    type: type,
                    isVisible: false,
                    size: type.defaultSize,
                    sortOrder: merged.count
                )
                modelContext.insert(config)
                merged.append(config)
            }
            try? modelContext.save()
            cards = merged.sorted { $0.sortOrder < $1.sortOrder }
        }
    }

    private func seedDefaults() {
        for (i, type) in ChartType.allCases.enumerated() {
            let config = ChartCardConfig(
                type: type,
                isVisible: type.defaultVisible,
                size: type.defaultSize,
                sortOrder: i
            )
            modelContext.insert(config)
        }
        try? modelContext.save()

        let descriptor = FetchDescriptor<ChartCardConfig>(
            sortBy: [SortDescriptor(\.sortOrder)]
        )
        cards = (try? modelContext.fetch(descriptor)) ?? []
    }

    // MARK: - Mutations

    func move(from source: IndexSet, to destination: Int) {
        var reordered = cards
        reordered.move(fromOffsets: source, toOffset: destination)
        for (i, card) in reordered.enumerated() { card.sortOrder = i }
        cards = reordered
        persist()
    }

    func toggleVisibility(for type: ChartType) {
        guard let index = cards.firstIndex(where: { $0.type == type }) else { return }
        cards[index].isVisible.toggle()
        persist()
    }

    func setSize(_ size: ChartSize, for type: ChartType) {
        guard let index = cards.firstIndex(where: { $0.type == type }) else { return }
        cards[index].sizeRaw = size.rawValue
        persist()
    }

    /// Saves the layout and republishes `cards`.
    ///
    /// `cards` holds `ChartCardConfig` reference types, so mutating a property of an
    /// element (size/visibility/order) does not change the array value and therefore
    /// does not fire `@Observable` invalidation for derived reads like `visibleCards`
    /// or the grid layout. Assigning a fresh array is the single, documented point that
    /// forces that invalidation — every mutator routes through here so none can forget
    /// it (which previously left a size change without a relayout).
    private func persist() {
        try? modelContext.save()
        // A fresh array (rather than `cards = cards`) makes the republish unambiguous —
        // the array value genuinely changes — and reads as intent, not a no-op.
        cards = Array(cards)
    }
}
