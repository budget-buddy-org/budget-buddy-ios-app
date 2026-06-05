import SwiftUI
import FactoryKit

/// The dedicated transaction search surface hosted by the bottom search tab
/// (`Tab(role: .search)`) on iPhone. Owns its own feature model so the search session is
/// independent of the Transactions screen's filters: typing here never alters that list.
struct TransactionSearchView: View {
    @Environment(RootCoordinator.self) private var coordinator
    @State private var model = TransactionsFeatureModel()
    @State private var searchText = ""
    /// Drives the search field's presentation. Starts `false` and is flipped to `true` on
    /// appear so the field becomes first responder (the keyboard shows) — initialising it
    /// `true` presents the field without focusing it. Cancelling search flips it back to
    /// `false`, which routes to the Transactions list.
    @State private var isSearchPresented = false

    var body: some View {
        content
            .navigationTitle("Search")
            .searchable(text: $searchText, isPresented: $isSearchPresented, prompt: "Search transactions")
            .accessibilityIdentifier(AID.Transactions.searchField)
            .onChange(of: searchText) { _, new in
                if new.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    model.clearSearch()
                } else {
                    model.updateSearch(new)
                }
            }
            .onChange(of: isSearchPresented) { _, presented in
                // Cancelling search returns to the Transactions screen rather than leaving
                // the user on a bare search tab.
                if !presented {
                    coordinator.selectedSection = .transactions
                }
            }
            // Re-arm presentation each time the tab is shown so re-tapping the pill reopens
            // the search field (the binding may have been left `false` after a cancel). Also
            // reset the query so each session starts fresh on recent transactions rather than
            // restoring the previous search's text and stale results.
            .onAppear {
                searchText = ""
                model.clearSearch()
                isSearchPresented = true
            }
            .task { await model.prepareForSearch() }
            .transactionEditorAndDeletion(model: model)
    }

    private var isQueryBlank: Bool {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @ViewBuilder
    private var content: some View {
        switch model.viewState {
        case .empty:
            // With a blank query the list defaults to recent transactions, so an empty
            // result here means there are no transactions at all; a non-blank query that
            // returns nothing shows the standard "no matches" state.
            if isQueryBlank {
                ContentUnavailableView(
                    "No Transactions",
                    systemImage: "tray",
                    description: Text("Your transactions will appear here.")
                )
            } else {
                ContentUnavailableView.search(text: searchText)
            }
        case .error(let appError) where model.transactions.isEmpty:
            ContentUnavailableView {
                Label(
                    appError.isTransport ? "Service Unavailable" : "Couldn’t Search",
                    systemImage: appError.isTransport ? "exclamationmark.icloud" : "exclamationmark.triangle"
                )
            } description: {
                Text(appError.isTransport
                    ? "The server couldn’t be reached. Check your connection and try again."
                    : appError.localizedDescription)
            }
        default:
            if model.transactions.isEmpty {
                // Recent list or query results not in yet (first page loading).
                ContentUnavailableView { ProgressView() }
            } else {
                TransactionDayList(model: model)
            }
        }
    }
}

#Preview {
    let _ = Container.registerMocks()
    NavigationStack { TransactionSearchView() }
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}
