import BudgetBuddyContracts
import SwiftUI
import FactoryKit
import BudgetBuddySharedUI

struct TransactionsRootView: View {
    @Environment(RootCoordinator.self) private var coordinator
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var model = TransactionsFeatureModel()

    var body: some View {
        transactionsContent
            .navigationTitle("Transactions")
            // iPhone uses the dedicated bottom search tab; iPad/Mac (no tab bar) keep an
            // inline search bar on the Transactions screen.
            .modifier(InlineSearchModifier(
                isEnabled: horizontalSizeClass == .regular,
                onChange: { model.updateSearch($0) }
            ))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        model.presentFilters()
                    } label: {
                        Label("Filters", systemImage: filterButtonSymbol)
                    }
                    .tint(model.hasActiveFilters ? .accentColor : nil)
                    .accessibilityIdentifier(AID.Transactions.filtersButton)
                    .accessibilityValue(model.hasActiveFilters ? "Filters active" : "No filters")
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
                    await model.showTransactions(with: pendingFilters)
                } else {
                    await model.loadIfNeeded()
                }
                if let prefill = coordinator.consumePendingAddTransactionPrefill() {
                    await model.presentCreate(prefill: prefill)
                } else if coordinator.consumePendingAddTransaction() {
                    await model.presentCreate()
                }
            }
            .sheet(isPresented: filtersSheetBinding) {
                TransactionFiltersView(model: model)
            }
            .transactionEditorAndDeletion(model: model)
            .refreshable {
                await model.refresh()
            }
        #if os(macOS)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        #endif
    }

    private var filterButtonSymbol: String {
        model.hasActiveFilters
            ? "line.3.horizontal.decrease.circle.fill"
            : "line.3.horizontal.decrease"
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
            TransactionDayList(model: model) {
                filterChipsSection
            }
        }
    }

    @ViewBuilder
    private var filterChipsSection: some View {
        if model.hasActiveFilters {
            Section {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(model.activeFilterChips) { chip in
                            FilterChipView(label: chip.label) {
                                Task { await model.removeFilter(chip.kind) }
                            }
                            .accessibilityIdentifier(AID.Transactions.filterChip)
                        }

                        Button {
                            Task { await model.clearAllFilters() }
                        } label: {
                            Text("Clear All")
                                .font(.subheadline.weight(.medium))
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier(AID.Transactions.clearFiltersButton)
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            }
        }
    }

    private var filtersSheetBinding: Binding<Bool> {
        Binding(
            get: { if case .filters = model.presentedSheet { return true }; return false },
            set: { isPresented in if !isPresented { model.dismissSheet() } }
        )
    }
}

/// A single removable active-filter chip: the filter label plus an `x` that removes it.
private struct FilterChipView: View {
    let label: String
    let onRemove: () -> Void

    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: 4) {
                Text(label)
                    .font(.subheadline)
                Image(systemName: "xmark")
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(.primary)
            .padding(.vertical, 6)
            .padding(.horizontal, 12)
        }
        .buttonStyle(.borderless)
        .glassCapsule()
        .accessibilityLabel("Remove filter: \(label)")
    }
}

/// Applies `.searchable` only when enabled, so the iPhone (compact) build can omit the
/// inline search bar in favor of the dedicated search tab. Owns its own search text so the
/// host view carries no search state on iPhone, where this modifier is a no-op.
private struct InlineSearchModifier: ViewModifier {
    let isEnabled: Bool
    let onChange: (String) -> Void
    @State private var text = ""

    func body(content: Content) -> some View {
        if isEnabled {
            content
                .searchable(text: $text, prompt: "Search transactions")
                .onChange(of: text) { _, new in onChange(new) }
        } else {
            content
        }
    }
}

#Preview {
    let _ = Container.registerMocks()
    NavigationStack { TransactionsRootView() }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}
