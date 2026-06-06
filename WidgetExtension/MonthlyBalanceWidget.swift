import AppIntents
import BudgetBuddyShared
import SwiftUI
import WidgetKit

struct MonthlyBalanceWidget: Widget {
    let kind = "org.BudgetBuddy.MonthlyBalance"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectTimeRangeIntent.self, provider: BudgetWidgetProvider()) { entry in
            MonthlyBalanceView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Monthly Balance")
        .description("Your net balance for the selected period.")
        .supportedFamilies([.systemSmall])
    }
}

private struct MonthlyBalanceView: View {
    let entry: BudgetWidgetEntry

    private var netBalance: Int64 {
        entry.snapshot.totalIncome - entry.snapshot.totalExpense
    }

    private var balanceColor: Color {
        netBalance >= 0 ? .green : .red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.timeRange.title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            if entry.hasData {
                Text(TransactionAmountFormatter.string(fromMinorUnits: abs(netBalance), currencyCode: entry.snapshot.currency))
                    .font(.title2.bold())
                    .foregroundStyle(balanceColor)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(entry.snapshot.currency)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Label("Tap to load", systemImage: "arrow.clockwise")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(DeepLink.dashboard(range: entry.timeRange).url)
    }
}

#Preview(as: .systemSmall) {
    MonthlyBalanceWidget()
} timeline: {
    BudgetWidgetEntry(date: .now, snapshot: .init(
        currency: "USD", totalIncome: 350_000, totalExpense: 210_000,
        recentTransactions: [], updatedAt: .now
    ), timeRange: .thisMonth, hasData: true)
    BudgetWidgetEntry(date: .now, snapshot: .placeholder, timeRange: .threeMonths, hasData: false)
}
