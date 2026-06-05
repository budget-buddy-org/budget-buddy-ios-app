import BudgetBuddyContracts
import SwiftUI
import FactoryKit

struct TransactionsRootView: View {
    @Environment(RootCoordinator.self) private var coordinator
    @State private var model = TransactionsFeatureModel()
    @State private var searchText = ""

    var body: some View {
        transactionsContent
            .navigationTitle("Transactions")
            .searchable(text: $searchText, prompt: "Search transactions")
            .onChange(of: searchText) { _, new in
                model.updateSearch(new)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        model.presentFilters()
                    } label: {
                        Label("Filters", systemImage: "line.3.horizontal.decrease")
                    }
                    .accessibilityIdentifier(AID.Transactions.filtersButton)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await model.presentCreate() }
                    } label: {
                        Label("Add Transaction", systemImage: "plus")
                    }
                    .buttonStyle(.glassProminent)
                    .accessibilityIdentifier(AID.Transactions.addButton)
                }
            }
            .task {
                if let pendingFilters = coordinator.consumePendingTransactionsFilters() {
                    searchText = pendingFilters.query ?? ""
                    await model.showTransactions(with: pendingFilters)
                } else {
                    await model.loadIfNeeded()
                }
            }
            .sheet(item: sheetBinding) { sheet in
                switch sheet {
                case .filters:
                    TransactionFiltersView(model: model)
                case .editor:
                    TransactionEditorView(model: model)
                }
            }
            .refreshable {
                await model.refresh()
            }
            .confirmationDialog(
                "Delete this transaction?",
                isPresented: deleteDialogBinding,
                titleVisibility: .visible,
                actions: {
                    Button("Delete", role: .destructive) {
                        // Capture the ID synchronously here — the binding setter fires
                        // after this action, so cancelDelete() can't race us.
                        if let id = model.deleteConfirmationID {
                            Task { await model.confirmDelete(transactionID: id) }
                        }
                    }
                    Button("Cancel", role: .cancel) {
                        // no-op: a .cancel button only needs to dismiss the dialog
                    }
                }, message: {
                    Text("This action cannot be undone.")
                }
            )
        #if os(macOS)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        #endif
    }

    @ViewBuilder
    private var transactionsContent: some View {
        switch model.viewState {
        case .idle:
            ContentUnavailableView {
                ProgressView("Loading Transactions")
            }
        case .loading where model.transactions.isEmpty:
            ContentUnavailableView {
                ProgressView("Loading Transactions")
            }
        case .empty:
            ContentUnavailableView(
                "No Transactions",
                systemImage: "tray",
                description: Text("Try adjusting your filters or add a new transaction.")
            )
        case .error(let appError) where model.transactions.isEmpty:
            ContentUnavailableView {
                Label(
                    appError.isTransport ? "Service Unavailable" : "Couldn’t Load Transactions",
                    systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
                )
            } description: {
                Text(appError.isTransport
                    ? "The server couldn’t be reached. Check your connection and try again."
                    : appError.localizedDescription)
            } actions: {
                Button("Retry") {
                    Task {
                        await model.reload()
                    }
                }
            }
        default:
            List {
                headerSection

                if case .error(let appError) = model.viewState, !model.transactions.isEmpty {
                    Section {
                        Label(
                            appError.isTransport ? "Service Unavailable" : appError.localizedDescription,
                            systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
                        )
                        .foregroundStyle(.orange)
                    }
                }

                ForEach(model.groupedTransactions) { day in
                    Section {
                        ForEach(day.transactions) { transaction in
                            TransactionRow(
                                transaction: transaction,
                                categoryName: model.categoryName(for: transaction),
                                onEdit: {
                                    Task {
                                        await model.presentEdit(transactionID: transaction.id)
                                    }
                                },
                                onDelete: {
                                    model.requestDelete(transactionID: transaction.id)
                                }
                            )
                        }
                    } header: {
                        dayHeader(day)
                    }
                }

                if model.isLoadingMore {
                    Section {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                    }
                }
            }
            .appListStyle()
            .onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y + geo.containerSize.height >= geo.contentSize.height - 300
            } action: { _, isNearBottom in
                if isNearBottom {
                    Task { await model.loadMore() }
                }
            }
        }
    }

    @ViewBuilder
    private var headerSection: some View {
        if let summary = model.activeFilterSummary {
            Section {
                Label(summary, systemImage: "line.3.horizontal.decrease.circle.fill")
                    .font(.subheadline)
                    .accessibilityIdentifier(AID.Transactions.filterSummaryLabel)
            }
        }
    }

    private func dayHeader(_ day: TransactionsFeatureModel.TransactionDay) -> some View {
        HStack {
            dayLabel(day.id)
            Spacer()
            if let currency = day.currency {
                Text(dayNetLabel(net: day.net, currencyCode: currency))
                    .fontWeight(.regular)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .textCase(nil)
        .accessibilityElement(children: .combine)
    }

    /// Day net total. Positive nets get an explicit `+`; the currency formatter already
    /// renders `-` for negatives and no sign for zero.
    private func dayNetLabel(net: Int64, currencyCode: String) -> String {
        let formatted = TransactionAmountFormatter.string(fromMinorUnits: net, currencyCode: currencyCode)
        return net > 0 ? "+" + formatted : formatted
    }

    /// Returns a localizable `Text` so the relative-day labels participate in
    /// `Localizable.strings` lookup; the formatted absolute date is a `String`
    /// value and bypasses localization automatically.
    private func dayLabel(_ date: Date) -> Text {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return Text("Today") }
        if calendar.isDateInYesterday(date) { return Text("Yesterday") }
        if calendar.isDateInTomorrow(date) { return Text("Tomorrow") }
        // Omit the year for dates in the current year; show it otherwise.
        let isCurrentYear = calendar.isDate(date, equalTo: .now, toGranularity: .year)
        let format = isCurrentYear
            ? Date.FormatStyle.dateTime.day().month(.abbreviated)
            : Date.FormatStyle.dateTime.day().month(.abbreviated).year()
        return Text(date.formatted(format))
    }

    private var deleteDialogBinding: Binding<Bool> {
        Binding(
            get: { model.deleteConfirmationID != nil },
            set: { isPresented in
                if !isPresented { model.cancelDelete() }
            }
        )
    }

    private var sheetBinding: Binding<TransactionsFeatureModel.Sheet?> {
        Binding(
            get: { model.presentedSheet },
            set: { _ in model.dismissSheet() }
        )
    }


}

private struct TransactionRow: View {
    let transaction: BudgetBuddyContracts.Transaction
    let categoryName: String?
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                if let categoryName {
                    Text(categoryName)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if transaction.date > .now {
                    ScheduledBadge()
                }
            }

            Spacer()

            Text(signedAmount)
                .font(.headline)
                .fontWeight(.regular)
                .monospacedDigit()
                .foregroundStyle(AmountStyle.color(for: transaction.type))
                .accessibilityLabel("\(transaction.type.rawValue.capitalized), \(amountText)")
        }
        .accessibilityIdentifier(AID.Transactions.transactionRow)
        .swipeActions {
            Button("Delete", role: .destructive, action: onDelete)
            Button("Edit", action: onEdit)
                .tint(.blue)
        }
        .contextMenu {
            Button("Edit", action: onEdit)
            Button("Delete", role: .destructive, action: onDelete)
        }
    }

    private var title: String {
        let trimmed = transaction.description?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty {
            return trimmed
        }
        return transaction.type == .expense ? "Expense" : "Income"
    }

    /// Amount prefixed with a sign that conveys direction now that the explicit
    /// income/expense label is gone: `+` for income, `-` for expense.
    private var signedAmount: String {
        let sign = transaction.type == .expense ? "-" : "+"
        return sign + amountText
    }

    private var amountText: String {
        TransactionAmountFormatter.string(
            fromMinorUnits: transaction.amount,
            currencyCode: transaction.currency
        )
    }
}

#Preview {
    let _ = Container.registerMocks()
    NavigationStack { TransactionsRootView() }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}
