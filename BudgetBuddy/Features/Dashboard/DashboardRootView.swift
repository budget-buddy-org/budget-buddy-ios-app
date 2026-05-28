import SwiftUI
import BudgetBuddyContracts
import FactoryKit

struct DashboardRootView: View {
    @State private var model = DashboardFeatureModel()
    @Environment(RootCoordinator.self) private var coordinator

    var body: some View {
        dashboardContent
            .navigationTitle("Dashboard")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    monthPicker
                }
            }
            .task(id: model.selectedMonth) {
                model.monthChanged()
                await model.loadIfNeeded()
            }
            .refreshable {
                await model.refresh()
            }
#if os(macOS)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
#endif
    }

    @ViewBuilder
    private var dashboardContent: some View {
        switch model.viewState {
        case .idle, 
                .loading where model.summary == nil:
            ContentUnavailableView {
                ProgressView("Loading Dashboard")
            }
        case .empty:
            ContentUnavailableView(
                "No Transactions",
                systemImage: "tray",
                description: Text("No transactions recorded for this month.")
            )
        case .error(let appError) where model.summary == nil:
            ContentUnavailableView {
                Label(
                    appError.isTransport ? "Service Unavailable" : "Couldn't Load Dashboard",
                    systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
                )
            } description: {
                Text(appError.isTransport
                    ? "The server couldn't be reached. Check your connection and try again."
                    : appError.localizedDescription)
            } actions: {
                Button("Retry") {
                    Task { await model.reload() }
                }
            }
        default:
            if let summary = model.summary {
                List {
                    if case .error(let appError) = model.viewState {
                        Section {
                            Label(
                                appError.isTransport ? "Service Unavailable" : appError.localizedDescription,
                                systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
                            )
                            .foregroundStyle(.orange)
                        }
                    }

                    Section("Summary") {
                        SummaryTotalsRow(summary: summary)
                    }

                    if !summary.breakdowns.isEmpty {
                        Section("By Category") {
                            ForEach(summary.breakdowns) { breakdown in
                                CategoryBreakdownRow(breakdown: breakdown) {
                                    drillDown(to: breakdown, summary: summary)
                                }
                            }
                        }
                    }

                    if !summary.recentTransactions.isEmpty {
                        Section {
                            ForEach(summary.recentTransactions) { tx in
                                RecentTransactionRow(transaction: tx)
                            }
                        } header: {
                            HStack {
                                Text("Recent Transactions")
                                Spacer()
                                Button("See All") {
                                    drillDownAll(summary: summary)
                                }
                                .font(.footnote)
                            }
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
    }

    private var monthPicker: some View {
        Menu {
            ForEach(recentMonths(), id: \.self) { components in
                Button(monthLabel(components)) {
                    model.selectedMonth = components
                }
            }
        } label: {
            Label(monthLabel(model.selectedMonth), systemImage: "calendar")
        }
    }

    private func recentMonths() -> [DateComponents] {
        let calendar = Calendar.current
        let now = Date.now
        return (0..<12).map { offset in
            let date = calendar.date(byAdding: .month, value: -offset, to: now)!
            return calendar.dateComponents([.year, .month], from: date)
        }
    }

    private func monthLabel(_ components: DateComponents) -> String {
        guard let date = Calendar.current.date(from: components) else { return "Unknown" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: date)
    }

    private func drillDownAll(summary: DashboardSummary) {
        let calendar = Calendar.current
        guard let year = summary.month.year, let month = summary.month.month,
              let start = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let end = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: start)
        else { return }

        coordinator.showTransactions(with: TransactionsFeatureModel.Filters(
            start: start,
            end: end
        ))
    }

    private func drillDown(to breakdown: DashboardSummary.CategoryBreakdown, summary: DashboardSummary) {
        let calendar = Calendar.current
        guard let year = summary.month.year, let month = summary.month.month,
              let start = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let end = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: start)
        else { return }

        coordinator.showTransactions(with: TransactionsFeatureModel.Filters(
            categoryId: breakdown.categoryId,
            start: start,
            end: end
        ))
    }
}

private struct SummaryTotalsRow: View {
    let summary: DashboardSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Expenses", systemImage: "arrow.up.circle")
                    .foregroundStyle(.red)
                Spacer()
                Text(formatted(summary.totalExpense, currency: summary.currency))
                    .foregroundStyle(.red)
                    .monospacedDigit()
            }
            HStack {
                Label("Income", systemImage: "arrow.down.circle")
                    .foregroundStyle(.green)
                Spacer()
                Text(formatted(summary.totalIncome, currency: summary.currency))
                    .foregroundStyle(.green)
                    .monospacedDigit()
            }
            Divider()
            HStack {
                Text("Net")
                    .fontWeight(.semibold)
                Spacer()
                let net = summary.totalIncome - summary.totalExpense
                Text(formatted(net, currency: summary.currency))
                    .fontWeight(.semibold)
                    .foregroundStyle(net >= 0 ? .green : .red)
                    .monospacedDigit()
            }
        }
        .font(.subheadline)
    }

    private func formatted(_ minorUnits: Int64, currency: String) -> String {
        let value = Double(minorUnits) / 100.0
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.string(from: NSNumber(value: value)) ?? "\(currency) \(value)"
    }
}

private struct RecentTransactionRow: View {
    let transaction: DashboardSummary.RecentTransaction

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.categoryName)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                if let desc = transaction.description {
                    Text(desc)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                HStack(spacing: 4) {
                    Text(transaction.date, style: .date)
                    if transaction.date > .now {
                        Image(systemName: "clock")
                            .accessibilityLabel("Scheduled")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.tertiary)
            }
            Spacer()
            Text(formattedAmount)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(transaction.type == .expense ? .red : .green)
        }
    }

    private var formattedAmount: String {
        let value = Double(transaction.amount) / 100.0
        let sign = transaction.type == .expense ? "-" : "+"
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = transaction.currency
        return sign + (formatter.string(from: NSNumber(value: value)) ?? "\(value)")
    }
}

private struct CategoryBreakdownRow: View {
    let breakdown: DashboardSummary.CategoryBreakdown
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(breakdown.categoryName)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(typeLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    if breakdown.totalExpense > 0 {
                        Text(formattedMinor(breakdown.totalExpense))
                            .foregroundStyle(.red)
                            .monospacedDigit()
                            .font(.subheadline)
                    }
                    if breakdown.totalIncome > 0 {
                        Text(formattedMinor(breakdown.totalIncome))
                            .foregroundStyle(.green)
                            .monospacedDigit()
                            .font(.subheadline)
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
    }

    private var typeLabel: String {
        if breakdown.totalExpense > 0 && breakdown.totalIncome > 0 { return "Expense & Income" }
        if breakdown.totalExpense > 0 { return "Expense" }
        return "Income"
    }

    private func formattedMinor(_ minor: Int64) -> String {
        let value = Double(minor) / 100.0
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

#Preview {
    let _ = Container.registerMocks()
    NavigationStack { DashboardRootView() }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}
