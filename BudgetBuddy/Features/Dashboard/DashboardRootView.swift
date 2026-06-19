import BudgetBuddyShared
import BudgetBuddySharedUI
import SwiftUI
import BudgetBuddyContracts
import FactoryKit

struct DashboardRootView: View {
    @State private var model = DashboardFeatureModel()
    @Environment(RootCoordinator.self) private var coordinator
    @AppStorage("dashboard.selectedRange") private var savedRangeRaw: String = TimeRange.thisMonth.rawValue
    /// Stored as `timeIntervalSinceReferenceDate`; -1 is the nil sentinel (no custom month persisted).
    @AppStorage("dashboard.customMonthTimestamp") private var savedCustomMonthTimestamp: Double = -1
#if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
#endif
    @State private var showCharts = false
    @State private var showMonthPicker = false

    private var monthPickerBinding: Binding<Date> {
        Binding(
            get: { model.selectedMonth ?? .now },
            set: { model.selectedMonth = $0 }
        )
    }

    /// Horizontal swipe over the content to step months — a shortcut alongside the
    /// strip. Only commits on a clearly horizontal drag so the list's vertical
    /// scrolling is left untouched (`simultaneousGesture`).
    private var monthSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > abs(dy) * 1.5, abs(dx) > 60 else { return }
                stepMonth(forward: dx < 0) // swipe left → next month
            }
    }

    /// Steps one month in the given direction. The change is intentionally *not*
    /// wrapped in `withAnimation`: animating the model mutation would also animate
    /// the whole List rebuild. Instead each moving part animates itself — the strip
    /// re-centres, the totals roll (`numericText`), the pill fades — which keeps the
    /// expensive content swap off the animation transaction. A haptic fires from
    /// `sensoryFeedback`.
    private func stepMonth(forward: Bool) {
        guard model.isMonthSelection,
              forward ? model.canGoToNextMonth : model.canGoToPreviousMonth
        else { return }
        if forward { model.goToNextMonth() } else { model.goToPreviousMonth() }
    }

    var body: some View {
        @Bindable var model = model
        dashboardContent
            .simultaneousGesture(monthSwipeGesture)
            .safeAreaInset(edge: .top, spacing: 0) {
                MonthNavigatorHeader(
                    config: MonthNavigatorConfig(
                        months: model.navigatorMonths,
                        selectedMonthID: model.displayedMonth,
                        isMonthSelection: model.isMonthSelection,
                        isViewingCurrentMonth: model.isViewingCurrentMonth,
                        rangeTitle: model.selectedRange.title,
                        menuAccessibilityIdentifier: AID.Dashboard.monthPickerButton,
                        chipAccessibilityIdentifier: AID.Dashboard.monthChip,
                        thisMonthAccessibilityIdentifier: AID.Dashboard.thisMonthButton,
                        onSelectMonth: { model.selectMonth($0) },
                        onThisMonth: { model.goToThisMonth() }
                    ),
                    selection: $model.selectedRange,
                    customMonth: $model.selectedMonth,
                    isPickingMonth: $showMonthPicker
                )
                .equatable()
            }
            .sensoryFeedback(.selection, trigger: model.periodKey)
            .navigationTitle("Dashboard")
            .toolbar {
#if os(iOS)
                // Compact only: on iPhone, Charts is reached from here rather than as
                // a tab, and the profile button lives here instead of the sidebar. On
                // iPad/macOS the sidebar already provides both.
                if horizontalSizeClass == .compact {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Charts", systemImage: "chart.bar.xaxis") {
                            showCharts = true
                        }
                    }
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
                // Restore saved selection before the first load. Custom month takes
                // priority; otherwise fall back to the saved preset range.
                if savedCustomMonthTimestamp != -1 {
                    model.selectedMonth = Date(timeIntervalSinceReferenceDate: savedCustomMonthTimestamp)
                } else if let range = TimeRange(rawValue: savedRangeRaw), range != model.selectedRange {
                    model.selectedRange = range
                } else {
                    await model.loadIfNeeded()
                }
            }
            .onChange(of: model.selectedRange) { _, newValue in
                savedRangeRaw = newValue.rawValue
            }
            .onChange(of: model.selectedMonth) { _, newValue in
                savedCustomMonthTimestamp = newValue.map { $0.timeIntervalSinceReferenceDate } ?? -1
            }
            .task(id: coordinator.pendingDashboardRange) {
                if let range = coordinator.consumePendingDashboardRange() {
                    model.selectedMonth = nil
                    model.selectedRange = range
                }
            }
            .sheet(isPresented: $showMonthPicker) {
                MonthYearPickerSheet(selectedDate: monthPickerBinding)
            }
            .refreshable {
                await model.refresh()
            }
            // A failed refresh with a summary still on screen → non-blocking transient toast.
            .errorToast(message: Binding(
                get: { model.transientErrorMessage },
                set: { if $0 == nil { model.dismissTransientError() } }
            )) {
                Task { await model.reload() }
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
            FeatureErrorView(title: "Couldn’t Load Dashboard", appError: appError) {
                Task { await model.reload() }
            }
        default:
            if let summary = model.summary {
                List {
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
                    // Empty tap action: the skeleton is non-interactive (`.allowsHitTesting(false)`).
                    CategoryBreakdownRow(breakdown: breakdown, currency: summary.currency) { /* non-interactive skeleton */ }
                }
            }

            Section("Recent Transactions") {
                ForEach(summary.recentTransactions) { tx in
                    RecentTransactionRow(transaction: tx)
                }
            }
        }
        .appListStyle()
        .skeleton(label: "Loading dashboard")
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
                    .contentTransition(.numericText())
                    .animation(.snappy, value: net)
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
                .contentTransition(.numericText())
                .animation(.snappy, value: value)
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
