import SwiftUI
import FactoryKit

/// The dedicated transaction search surface hosted by the bottom search tab
/// (`Tab(role: .search)`) on iPhone. Owns its own feature model so the search session is
/// independent of the Transactions screen's filters: typing here never alters that list.
struct TransactionSearchView: View {
    @Environment(RootCoordinator.self) private var coordinator
    @State private var model = TransactionsFeatureModel()
    @State private var searchText = ""
    /// Drives the search field's presentation. Flipped to `true` on appear to present the
    /// search UI; cancelling search flips it back to `false`, which routes to the Transactions
    /// list.
    @State private var isSearchPresented = false
    /// Drives keyboard focus on the search field. `isPresented` only *presents* the bar — it
    /// does not request first responder, so the keyboard wouldn't show on first appear. The
    /// dedicated `.searchFocused(_:)` API is what brings the keyboard up.
    @FocusState private var isSearchFieldFocused: Bool

    var body: some View {
        content
            .navigationTitle("Search")
            .searchable(text: $searchText, isPresented: $isSearchPresented, prompt: "Search transactions")
            .searchFocused($isSearchFieldFocused)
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
            // Move first responder to the search field once it's presented. The field is
            // installed into the responder chain asynchronously, so on the *first* open it
            // isn't ready when `onAppear` runs and a lone focus request is silently dropped —
            // the keyboard never appears. Re-assert focus across a short window so a request
            // lands once the field exists. (A single set + early-return doesn't work: once the
            // `@FocusState` is set it reads back `true` even while the field is still absent, so
            // there's no reliable "did it take" signal to break on.) Keyed on `isSearchPresented`
            // so it re-arms on every re-open.
            // The field's responder install resolves within an iteration or two in practice; the
            // 6 × 50 ms = 300 ms ceiling is a generous upper bound that still lands the focus on
            // any device Apple ships iOS 26 on. Later iterations are harmless no-ops once focused.
            .task(id: isSearchPresented) {
                guard isSearchPresented else { return }
                for _ in 0..<6 {
                    try? await Task.sleep(for: .milliseconds(50))
                    isSearchFieldFocused = true
                }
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
                // First page still loading — use the same skeleton as the Transactions list so
                // search doesn't fall back to a lone spinner.
                TransactionsSkeletonView()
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
