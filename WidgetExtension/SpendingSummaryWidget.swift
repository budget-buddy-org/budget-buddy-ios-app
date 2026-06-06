import AppIntents
import BudgetBuddyShared
import SwiftUI
import WidgetKit

struct SpendingSummaryWidget: Widget {
    let kind = "org.BudgetBuddy.SpendingSummary"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectTimeRangeIntent.self, provider: BudgetWidgetProvider()) { entry in
            SpendingSummaryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Spending Summary")
        .description("Income and expenses at a glance.")
        .supportedFamilies([.systemMedium])
    }
}

private struct SpendingSummaryView: View {
    let entry: BudgetWidgetEntry

    private var netBalance: Int64 {
        entry.snapshot.totalIncome - entry.snapshot.totalExpense
    }

    private var netBalanceColor: Color {
        netBalance >= 0 ? .green : .red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Net Balance")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(entry.timeRange.title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if entry.hasData {
                Text(TransactionAmountFormatter.string(fromMinorUnits: abs(netBalance), currencyCode: entry.snapshot.currency))
                    .font(.title3.bold())
                    .foregroundStyle(netBalanceColor)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)

                Divider()

                HStack(spacing: 0) {
                    summaryColumn(
                        label: "Income",
                        amount: entry.snapshot.totalIncome,
                        color: .green
                    )
                    Spacer()
                    summaryColumn(
                        label: "Expenses",
                        amount: entry.snapshot.totalExpense,
                        color: .red
                    )
                }
            } else {
                Spacer()
                Label("Tap to load data", systemImage: "arrow.clockwise")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .widgetURL(DeepLink.dashboard(range: entry.timeRange).url)
    }

    private func summaryColumn(label: String, amount: Int64, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(TransactionAmountFormatter.string(fromMinorUnits: amount, currencyCode: entry.snapshot.currency))
                .font(.callout.bold())
                .foregroundStyle(color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
    }
}

#Preview(as: .systemMedium) {
    SpendingSummaryWidget()
} timeline: {
    BudgetWidgetEntry(date: .now, snapshot: .init(
        currency: "USD", totalIncome: 500_000, totalExpense: 320_000,
        recentTransactions: [], updatedAt: .now
    ), timeRange: .thisMonth, hasData: true)
    BudgetWidgetEntry(date: .now, snapshot: .placeholder, timeRange: .sixMonths, hasData: false)
}
