import BudgetBuddyShared
import BudgetBuddySharedUI
import SwiftUI
import BudgetBuddyContracts
import FactoryKit

struct DashboardRootView: View {
    @State private var model = DashboardFeatureModel()
    @Environment(RootCoordinator.self) private var coordinator
    @AppStorage("dashboard.selectedRange") private var savedRangeRaw: String = TimeRange.thisMonth.rawValue
#if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
#endif
    @State private var showCharts = false

    var body: some View {
        @Bindable var model = model
        dashboardContent
            .navigationTitle("Dashboard")
            .toolbar {
#if os(iOS)
                // On iPhone, Charts is reached from here rather than as a tab.
                // On iPad/macOS the sidebar already lists it.
                if horizontalSizeClass == .compact {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Charts", systemImage: "chart.bar.xaxis") {
                            showCharts = true
                        }
                    }
                }
#endif
                ToolbarItem(placement: .primaryAction) {
                    TimeRangeMenu(selection: $model.selectedRange)
                        .accessibilityIdentifier(AID.Dashboard.monthPickerButton)
                }
#if os(iOS)
                // Compact only: the split-view layout hosts the profile button in
                // the sidebar instead, so it isn't duplicated on the Dashboard.
                if horizontalSizeClass == .compact {
                    profileToolbarItems { coordinator.isPresentingSettings = true }
                }
#endif
            }
            .sheet(isPresented: $showCharts) {
                NavigationStack {
                    ChartsRootView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { showCharts = false }
                            }
                        }
                }
            }
            .task {
                if let range = TimeRange(rawValue: savedRangeRaw) {
                    model.selectedRange = range
                }
            }
            .onChange(of: model.selectedRange) { _, newValue in
                savedRangeRaw = newValue.rawValue
            }
            .task(id: coordinator.pendingDashboardRange) {
                if let range = coordinator.consumePendingDashboardRange() {
                    model.selectedRange = range
                }
            }
            .task(id: model.selectedRange) {
                model.rangeChanged()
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
            DashboardSkeletonView()
        case .empty:
            ContentUnavailableView(
                "No Transactions",
                systemImage: "tray",
                description: Text("No transactions recorded for this period.")
            )
        case .error(let appError) where model.summary == nil:
            ContentUnavailableView {
                Label(
                    appError.isTransport ? "Service Unavailable" : "Couldn’t Load Dashboard",
                    systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
                )
            } description: {
                Text(appError.isTransport
                    ? "The server couldn’t be reached. Check your connection and try again."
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
                                CategoryBreakdownRow(breakdown: breakdown, currency: summary.currency) {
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
                                .accessibilityIdentifier(AID.Dashboard.seeAllButton)
                            }
                        }
                    }
                }
                .appListStyle()
            }
        }
    }

    private func drillDownAll(summary: DashboardSummary) {
        coordinator.showTransactions(with: TransactionsFeatureModel.Filters(
            start: summary.interval?.start,
            end: summary.interval?.end
        ))
    }

    private func drillDown(to breakdown: DashboardSummary.CategoryBreakdown, summary: DashboardSummary) {
        coordinator.showTransactions(with: TransactionsFeatureModel.Filters(
            categoryId: breakdown.categoryId,
            start: summary.interval?.start,
            end: summary.interval?.end
        ))
    }
}

/// Layout-accurate loading placeholder for the Dashboard.
///
/// Renders the same section structure and row views as the loaded state, fed
/// representative sample data, then redacts everything as placeholders and adds
/// a shimmer on top. Reusing the real rows keeps the skeleton in lock-step with
/// the loaded layout, so the transition from loading to data has no visible
/// shift. The container is non-interactive and exposed to VoiceOver as a single
/// "Loading dashboard" element.
private struct DashboardSkeletonView: View {
    private let summary = DashboardSummary.placeholder

    var body: some View {
        List {
            Section("Summary") {
                SummaryTotalsRow(summary: summary)
            }

            Section("By Category") {
                ForEach(summary.breakdowns) { breakdown in
                    CategoryBreakdownRow(breakdown: breakdown, currency: summary.currency) {}
                }
            }

            Section("Recent Transactions") {
                ForEach(summary.recentTransactions) { tx in
                    RecentTransactionRow(transaction: tx)
                }
            }
        }
        .appListStyle()
        .redacted(reason: .placeholder)
        .shimmering()
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel("Loading dashboard")
        .accessibilityAddTraits(.updatesFrequently)
    }
}

private extension DashboardSummary {
    /// Representative sample used to size the redacted skeleton rows. Values are
    /// arbitrary; only their rough shape (number of rows, presence of amounts)
    /// matters once redacted.
    static var placeholder: DashboardSummary {
        let pastDate = Date(timeIntervalSinceNow: -86_400)
        return DashboardSummary(
            interval: nil,
            totalExpense: 128_000,
            totalIncome: 342_000,
            currency: "USD",
            breakdowns: (0..<4).map { index in
                // Alternate income-bearing rows so the skeleton also reserves
                // space for the two-line amount layout that real categories with
                // both expense and income render, avoiding a loaded-state shift.
                CategoryBreakdown(
                    categoryId: UUID(),
                    categoryName: "Category placeholder",
                    totalExpense: 42_000,
                    totalIncome: index.isMultiple(of: 2) ? 15_000 : 0
                )
            },
            recentTransactions: (0..<5).map { _ in
                RecentTransaction(
                    id: UUID(),
                    date: pastDate,
                    description: "Transaction placeholder",
                    amount: 12_000,
                    type: .expense,
                    currency: "USD",
                    categoryName: "Category placeholder"
                )
            }
        )
    }
}

private struct SummaryTotalsRow: View {
    let summary: DashboardSummary

    var body: some View {
        let net = summary.totalIncome - summary.totalExpense
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Net")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(formatted(net, currency: summary.currency))
                    .font(.largeTitle.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(AmountStyle.netColor(net))
            }

            HStack(alignment: .top, spacing: 12) {
                supportingColumn("Expenses", value: summary.totalExpense, type: .expense)
                Divider()
                supportingColumn("Income", value: summary.totalIncome, type: .income)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func supportingColumn(_ title: String, value: Int64, type: TransactionType) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: AmountStyle.directionIcon(for: type))
                    .imageScale(.small)
                    .foregroundStyle(AmountStyle.summaryColor(for: type))
                    .accessibilityHidden(true)
                Text(title)
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
            Text(formatted(value, currency: summary.currency))
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(AmountStyle.summaryColor(for: type))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func formatted(_ minorUnits: Int64, currency: String) -> String {
        TransactionAmountFormatter.string(fromMinorUnits: minorUnits, currencyCode: currency)
    }
}

private struct RecentTransactionRow: View {
    let transaction: DashboardSummary.RecentTransaction

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.categoryName)
                    .font(.rowTitle)
                    .foregroundStyle(.primary)
                if let desc = transaction.description {
                    Text(desc)
                        .font(.rowSubtitle)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(transaction.date, style: .date)
                    .font(.rowMetadata)
                    .foregroundStyle(.tertiary)
                if transaction.date > .now {
                    ScheduledBadge()
                }
            }
            Spacer()
            Text(formattedAmount)
                .font(.rowAmount)
                .foregroundStyle(AmountStyle.color(for: transaction.type))
        }
    }

    private var formattedAmount: String {
        let sign = transaction.type == .expense ? "-" : "+"
        let amount = TransactionAmountFormatter.string(
            fromMinorUnits: transaction.amount,
            currencyCode: transaction.currency
        )
        return sign + amount
    }
}

private struct CategoryBreakdownRow: View {
    let breakdown: DashboardSummary.CategoryBreakdown
    let currency: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Text(breakdown.categoryName)
                    .font(.rowTitle)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    if breakdown.totalExpense > 0 {
                        Text(formattedMinor(breakdown.totalExpense))
                            .font(.rowAmount)
                            .foregroundStyle(AmountStyle.color(for: .expense))
                    }
                    if breakdown.totalIncome > 0 {
                        Text(formattedMinor(breakdown.totalIncome))
                            .font(.rowAmount)
                            .foregroundStyle(AmountStyle.color(for: .income))
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.rowMetadata)
                    .foregroundStyle(.tertiary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("\(AID.Dashboard.categoryBreakdownRow).\(breakdown.categoryName)")
    }

    private func formattedMinor(_ minor: Int64) -> String {
        TransactionAmountFormatter.string(fromMinorUnits: minor, currencyCode: currency)
    }
}

#Preview {
    let _ = Container.registerMocks()
    NavigationStack { DashboardRootView() }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}
