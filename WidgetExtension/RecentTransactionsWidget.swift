import BudgetBuddyShared
import SwiftUI
import WidgetKit

struct RecentTransactionsWidget: Widget {
    let kind = "org.BudgetBuddy.RecentTransactions"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RecentTransactionsProvider()) { entry in
            RecentTransactionsView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Recent Transactions")
        .description("A quick look at your latest transactions.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct RecentTransactionsProvider: TimelineProvider {
    func placeholder(in context: Context) -> BudgetWidgetEntry {
        .init(date: .now, snapshot: .placeholder, timeRange: .thisMonth, hasData: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (BudgetWidgetEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        completion(.init(date: .now, snapshot: loaded ?? .placeholder, timeRange: .thisMonth, hasData: loaded != nil))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BudgetWidgetEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        let entry = BudgetWidgetEntry(date: .now, snapshot: loaded ?? .placeholder, timeRange: .thisMonth, hasData: loaded != nil)
        let refresh = Calendar.current.date(byAdding: .minute, value: 15, to: .now)!
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

private struct RecentTransactionsView: View {
    let entry: BudgetWidgetEntry

    @Environment(\.widgetFamily) private var family

    private var maxRows: Int { family == .systemLarge ? 5 : 3 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Recent Transactions")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            if entry.snapshot.recentTransactions.isEmpty {
                Spacer()
                Text("No transactions yet")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                ForEach(entry.snapshot.recentTransactions.prefix(maxRows)) { tx in
                    Link(destination: DeepLink.transactions.url) {
                        TransactionRow(tx: tx, currency: entry.snapshot.currency)
                    }
                    if tx.id != entry.snapshot.recentTransactions.prefix(maxRows).last?.id {
                        Divider()
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .widgetURL(DeepLink.transactions.url)
    }
}

private struct TransactionRow: View {
    let tx: WidgetSnapshot.RecentTx
    let currency: String

    private var amountColor: Color { tx.isExpense ? .red : .green }
    private var signedAmount: Int64 { tx.isExpense ? -tx.amount : tx.amount }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(tx.categoryName)
                    .font(.caption.bold())
                    .lineLimit(1)
                Text(tx.date, style: .date)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(TransactionAmountFormatter.string(fromMinorUnits: abs(tx.amount), currencyCode: tx.currency))
                .font(.caption.bold())
                .foregroundStyle(amountColor)
        }
    }
}

#Preview(as: .systemMedium) {
    RecentTransactionsWidget()
} timeline: {
    BudgetWidgetEntry(date: .now, snapshot: .sampleWithTransactions, timeRange: .thisMonth, hasData: true)
}

#Preview(as: .systemLarge) {
    RecentTransactionsWidget()
} timeline: {
    BudgetWidgetEntry(date: .now, snapshot: .sampleWithTransactions, timeRange: .thisMonth, hasData: true)
}

private extension WidgetSnapshot {
    static let sampleWithTransactions = WidgetSnapshot(
        currency: "USD",
        totalIncome: 500_000,
        totalExpense: 320_000,
        recentTransactions: [
            .init(id: UUID(), date: .now, description: nil, amount: 4_500, isExpense: true, categoryName: "Groceries", currency: "USD"),
            .init(id: UUID(), date: .now.addingTimeInterval(-86_400), description: nil, amount: 200_000, isExpense: false, categoryName: "Salary", currency: "USD"),
            .init(id: UUID(), date: .now.addingTimeInterval(-172_800), description: nil, amount: 1_299, isExpense: true, categoryName: "Transport", currency: "USD"),
            .init(id: UUID(), date: .now.addingTimeInterval(-259_200), description: nil, amount: 8_000, isExpense: true, categoryName: "Dining", currency: "USD"),
            .init(id: UUID(), date: .now.addingTimeInterval(-345_600), description: nil, amount: 5_000, isExpense: true, categoryName: "Entertainment", currency: "USD"),
        ],
        updatedAt: .now
    )
}
