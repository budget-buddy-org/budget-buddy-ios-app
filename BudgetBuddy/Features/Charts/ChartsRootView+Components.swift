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
            .frame(height: 260)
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

                BarMark(
                    x: .value("Month", entry.month, unit: .month),
                    y: .value("Expense", entry.expense)
                )
                .position(by: .value("Type", "Expense"))
                .foregroundStyle(AmountStyle.summaryColor(for: .expense))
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
        .frame(height: 240)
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

            LineMark(
                x: .value("Date", point.date),
                y: .value("Net", point.cumulativeNet)
            )
            .foregroundStyle(.blue)
            .interpolationMethod(.monotone)
        }
        .frame(height: 240)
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
            }
            .frame(height: 220)
        }
    }
}
