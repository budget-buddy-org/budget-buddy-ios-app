import BudgetBuddyShared
import BudgetBuddySharedUI
import SwiftUI
import Charts
import BudgetBuddyContracts

// MARK: - Empty state

/// Compact placeholder for an individual chart section. Kept small (rather than a
/// full `ContentUnavailableView`) because several sections can be empty at once.
struct ChartEmptyState: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 120)
    }
}

// MARK: - Loading skeleton

/// Layout-accurate loading placeholder for the Charts screen.
///
/// Rebuilds the loaded scaffold — the summary-card grid plus several titled chart
/// sections whose bodies are placeholder blocks sized like the real charts — then
/// redacts and shimmers the whole thing via `.skeleton`. Chart bodies use plain
/// shapes rather than feeding sample data into Swift Charts, keeping the skeleton
/// cheap while preserving the layout so there's no shift into the loaded state.
struct ChartsSkeletonView: View {
    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                GlassGroup(spacing: 12) {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(["Income", "Expense", "Net", "Savings Rate"], id: \.self) { title in
                            summaryCard(title)
                        }
                    }
                }

                chartCard(title: "Spending by Category", height: 220)
                chartCard(title: "Income vs Expense", height: 200)
                chartCard(title: "Net Balance Trend", height: 200)
            }
            .padding()
        }
        .skeleton(label: "Loading charts")
    }

    private func summaryCard(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("$0,000")
                .font(.title3.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .glassCard(cornerRadius: 12)
    }

    private func chartCard(title: String, height: CGFloat) -> some View {
        ChartSection(title: title) {
            RoundedRectangle(cornerRadius: 12)
                .fill(.quaternary)
                .frame(maxWidth: .infinity)
                .frame(height: height)
        }
    }
}

// MARK: - Section wrapper

struct ChartSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Summary cards

struct SummaryCardsView: View {
    let model: ChartsFeatureModel

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        GlassGroup(spacing: 12) {
            LazyVGrid(columns: columns, spacing: 12) {
                card("Income", value: model.totalIncome, tint: AmountStyle.color(for: .income))
                card("Expense", value: model.totalExpense, tint: AmountStyle.color(for: .expense))
                card("Net", value: model.totalNet, tint: AmountStyle.netColor(model.totalNet))
                savingsCard
            }
        }
    }

    private func card(_ title: String, value: Int64, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(TransactionAmountFormatter.string(fromMinorUnits: value, currencyCode: model.displayCurrency))
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .glassCard(cornerRadius: 12)
    }

    private var savingsCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Savings Rate")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(model.savingsRate.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "—")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .glassCard(cornerRadius: 12)
    }
}

// MARK: - Category donut

struct CategoryDonutChart: View {
    let slices: [ChartsFeatureModel.CategorySlice]
    let currency: String

    @State private var selectedValue: Int64?

    private var total: Int64 {
        slices.reduce(0) { $0 + $1.total }
    }

    /// Maps the angular selection (a cumulative position along the ring) to a slice.
    private var selectedSlice: ChartsFeatureModel.CategorySlice? {
        guard let selectedValue else { return nil }
        var cumulative: Int64 = 0
        for slice in slices {
            cumulative += slice.total
            if selectedValue <= cumulative { return slice }
        }
        return nil
    }

    var body: some View {
        if slices.isEmpty {
            emptyState
        } else {
            Chart(slices) { slice in
                SectorMark(
                    angle: .value("Amount", slice.total),
                    innerRadius: .ratio(0.6),
                    angularInset: 1.5
                )
                .cornerRadius(4)
                .foregroundStyle(slice.color)
                .opacity(selectedSlice == nil || selectedSlice?.id == slice.id ? 1 : 0.35)
                .accessibilityLabel(slice.name)
                .accessibilityValue(TransactionAmountFormatter.string(fromMinorUnits: slice.total, currencyCode: currency))
            }
            .chartAngleSelection(value: $selectedValue)
            .chartLegend(position: .bottom, alignment: .leading)
            .chartBackground { _ in
                centerLabel
            }
            .animation(.smooth, value: selectedSlice?.id)
        }
    }

    private var centerLabel: some View {
        VStack(spacing: 2) {
            Text(selectedSlice?.name ?? "Total Spent")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(TransactionAmountFormatter.string(fromMinorUnits: selectedSlice?.total ?? total, currencyCode: currency))
                .font(.headline)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }

    private var emptyState: some View {
        ChartEmptyState(message: "No expenses in this period.")
    }
}

// MARK: - Income vs expense bars

struct IncomeExpenseBarChart: View {
    let data: [ChartsFeatureModel.MonthlyIncomeExpense]
    let currency: String

    var body: some View {
        Chart {
            ForEach(data) { entry in
                BarMark(
                    x: .value("Month", entry.month, unit: .month),
                    y: .value("Income", entry.income)
                )
                .position(by: .value("Type", "Income"))
                .foregroundStyle(AmountStyle.summaryColor(for: .income))
                .accessibilityLabel("\(markMonthLabel(entry.month)), Income")
                .accessibilityValue(markAmountLabel(entry.income, currency: currency))

                BarMark(
                    x: .value("Month", entry.month, unit: .month),
                    y: .value("Expense", entry.expense)
                )
                .position(by: .value("Type", "Expense"))
                .foregroundStyle(AmountStyle.summaryColor(for: .expense))
                .accessibilityLabel("\(markMonthLabel(entry.month)), Expense")
                .accessibilityValue(markAmountLabel(entry.expense, currency: currency))
            }
        }
        .chartForegroundStyleScale([
            "Income": AmountStyle.summaryColor(for: .income),
            "Expense": AmountStyle.summaryColor(for: .expense)
        ])
        .chartXAxis {
            AxisMarks(values: .stride(by: .month)) { value in
                AxisValueLabel(format: .dateTime.month(.abbreviated))
            }
        }
    }
}

// MARK: - Net balance line

struct NetBalanceLineChart: View {
    let points: [ChartsFeatureModel.NetBalancePoint]
    let currency: String

    var body: some View {
        Chart(points) { point in
            AreaMark(
                x: .value("Date", point.date),
                y: .value("Net", point.cumulativeNet)
            )
            .foregroundStyle(.blue.opacity(0.15))
            // The line carries the VoiceOver reading; hide the fill so each point isn't announced twice.
            .accessibilityHidden(true)

            LineMark(
                x: .value("Date", point.date),
                y: .value("Net", point.cumulativeNet)
            )
            .foregroundStyle(.blue)
            .interpolationMethod(.monotone)
            .accessibilityLabel(markDayLabel(point.date))
            .accessibilityValue(markAmountLabel(point.cumulativeNet, currency: currency))
        }
    }
}

// MARK: - Top categories (horizontal bars)

struct TopCategoriesBarChart: View {
    let slices: [ChartsFeatureModel.CategorySlice]
    let currency: String

    private var top: [ChartsFeatureModel.CategorySlice] {
        Array(slices.prefix(8))
    }

    var body: some View {
        if top.isEmpty {
            ChartEmptyState(message: "No expenses in this period.")
        } else {
            Chart(top) { slice in
                BarMark(
                    x: .value("Amount", slice.total),
                    y: .value("Category", slice.name)
                )
                .foregroundStyle(slice.color)
                .accessibilityLabel(slice.name)
                .accessibilityValue(markAmountLabel(slice.total, currency: currency))
                .annotation(position: .trailing, alignment: .leading) {
                    Text(TransactionAmountFormatter.string(fromMinorUnits: slice.total, currencyCode: currency))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .chartYAxis {
                AxisMarks(preset: .aligned)
            }
            .frame(height: CGFloat(top.count) * 36 + 20)
        }
    }
}

// MARK: - Daily spending

struct DailySpendingBarChart: View {
    let data: [ChartsFeatureModel.DailySpending]
    let currency: String

    var body: some View {
        if data.isEmpty {
            ChartEmptyState(message: "No spending in this period.")
        } else {
            Chart(data) { entry in
                BarMark(
                    x: .value("Day", entry.day, unit: .day),
                    y: .value("Expense", entry.expense)
                )
                .foregroundStyle(AmountStyle.summaryColor(for: .expense))
                .accessibilityLabel(markDayLabel(entry.day))
                .accessibilityValue(markAmountLabel(entry.expense, currency: currency))
            }
        }
    }
}

// MARK: - Monthly spending trend

struct MonthlySpendingLineChart: View {
    let data: [ChartsFeatureModel.MonthlyIncomeExpense]
    let currency: String

    var body: some View {
        if data.isEmpty {
            ChartEmptyState(message: "No spending data in this period.")
        } else {
            Chart(data) { entry in
                AreaMark(
                    x: .value("Month", entry.month, unit: .month),
                    y: .value("Expense", entry.expense)
                )
                .foregroundStyle(.orange.opacity(0.15))
                .accessibilityHidden(true)

                LineMark(
                    x: .value("Month", entry.month, unit: .month),
                    y: .value("Expense", entry.expense)
                )
                .foregroundStyle(.orange)
                .interpolationMethod(.monotone)
                .accessibilityLabel(markMonthLabel(entry.month))
                .accessibilityValue(markAmountLabel(entry.expense, currency: currency))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                }
            }
        }
    }
}

// MARK: - Budget progress

struct BudgetProgressChart: View {
    let items: [ChartsFeatureModel.BudgetProgressItem]
    let currency: String

    /// When set, the user can't rely on the red/orange/green bar color to spot an
    /// over-budget category, so a warning glyph is added beside the percentage.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private func barColor(_ ratio: Double) -> Color {
        if ratio > 1.0 {
            .red
        } else if ratio > 0.8 {
            .orange
        } else {
            .green
        }
    }

    var body: some View {
        if items.isEmpty {
            ChartEmptyState(message: "Set budgets on categories to see progress.")
        } else {
            Chart(items) { item in
                BarMark(
                    x: .value("Spent", item.spentAmount),
                    y: .value("Category", item.name)
                )
                .foregroundStyle(barColor(item.utilizationRatio))
                .cornerRadius(4)
                .accessibilityLabel(item.name)
                .accessibilityValue(accessibilityValue(for: item))
                .annotation(position: .trailing, alignment: .leading, spacing: 4) {
                    HStack(spacing: 2) {
                        if differentiateWithoutColor, item.utilizationRatio > 1.0 {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .imageScale(.small)
                                .accessibilityHidden(true)
                        }
                        Text(item.utilizationRatio, format: .percent.precision(.fractionLength(0)))
                            .fontWeight(.medium)
                    }
                    .font(.caption)
                    .foregroundStyle(barColor(item.utilizationRatio))
                }
            }
            // Scale x-axis to 120% of max budget so trailing annotations have room
            .chartXScale(domain: 0...(items.map(\.budgetAmount).max().map { $0 * 6 / 5 } ?? 100))
            .chartXAxis(.hidden)
            .frame(height: CGFloat(items.count) * 44 + 8)
        }
    }

    /// Spoken budget status, e.g. "$120 of $100, 120%".
    private func accessibilityValue(for item: ChartsFeatureModel.BudgetProgressItem) -> String {
        let spent = markAmountLabel(item.spentAmount, currency: currency)
        let budget = markAmountLabel(item.budgetAmount, currency: currency)
        let percent = item.utilizationRatio.formatted(.percent.precision(.fractionLength(0)))
        return "\(spent) of \(budget), \(percent)"
    }
}

// MARK: - Savings rate trend

struct SavingsRateTrendChart: View {
    let data: [ChartsFeatureModel.MonthlyIncomeExpense]

    private struct RatePoint: Identifiable {
        var id: Date { month }
        let month: Date
        let rate: Double
    }

    private var points: [RatePoint] {
        data.compactMap { entry in
            guard entry.income > 0 else { return nil }
            return RatePoint(
                month: entry.month,
                rate: Double(entry.income - entry.expense) / Double(entry.income)
            )
        }
    }

    var body: some View {
        if points.isEmpty {
            ChartEmptyState(message: "No income data in this period.")
        } else {
            Chart(points) { point in
                AreaMark(
                    x: .value("Month", point.month, unit: .month),
                    y: .value("Rate", point.rate)
                )
                .foregroundStyle(.teal.opacity(0.15))
                .accessibilityHidden(true)

                LineMark(
                    x: .value("Month", point.month, unit: .month),
                    y: .value("Rate", point.rate)
                )
                .foregroundStyle(.teal)
                .interpolationMethod(.monotone)
                .accessibilityLabel(markMonthLabel(point.month))
                .accessibilityValue(point.rate.formatted(.percent.precision(.fractionLength(0))))
            }
            .chartYAxis {
                AxisMarks { value in
                    if let rate = value.as(Double.self) {
                        AxisValueLabel(rate.formatted(.percent.precision(.fractionLength(0))))
                    }
                    AxisGridLine()
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                }
            }
            .chartYScale(domain: .automatic(includesZero: true))
        }
    }
}

// MARK: - Accessibility helpers

/// Formats a minor-units amount for a chart mark's VoiceOver value.
private func markAmountLabel(_ minorUnits: Int64, currency: String) -> String {
    TransactionAmountFormatter.string(fromMinorUnits: minorUnits, currencyCode: currency)
}

/// Wide month + year for a monthly mark's VoiceOver label, e.g. "March 2026".
private func markMonthLabel(_ date: Date) -> String {
    date.formatted(.dateTime.month(.wide).year())
}

/// Wide month + day for a daily mark's VoiceOver label, e.g. "March 14".
private func markDayLabel(_ date: Date) -> String {
    date.formatted(.dateTime.month(.wide).day())
}

// MARK: - Chart content factory

/// Shared factory used by ChartsRootView and AddChartCatalogView (mini-previews).
@ViewBuilder
func chartContent(for type: ChartType, model: ChartsFeatureModel) -> some View {
    switch type {
    case .monthlySpending:
        MonthlySpendingLineChart(data: model.monthlyIncomeExpense, currency: model.displayCurrency)
    case .spendingByCategory:
        CategoryDonutChart(slices: model.categoryBreakdown, currency: model.displayCurrency)
    case .incomeVsExpense:
        IncomeExpenseBarChart(data: model.monthlyIncomeExpense, currency: model.displayCurrency)
    case .netBalance:
        NetBalanceLineChart(points: model.netBalanceSeries, currency: model.displayCurrency)
    case .topCategories:
        TopCategoriesBarChart(slices: model.categoryBreakdown, currency: model.displayCurrency)
    case .dailySpending:
        DailySpendingBarChart(data: model.dailySpending, currency: model.displayCurrency)
    case .budgetProgress:
        BudgetProgressChart(items: model.budgetProgress, currency: model.displayCurrency)
    case .savingsRate:
        SavingsRateTrendChart(data: model.monthlyIncomeExpense)
    }
}
