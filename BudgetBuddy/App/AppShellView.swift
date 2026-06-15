import BudgetBuddySharedUI
import SwiftUI
import FactoryKit

struct AppShellView: View {

    @Environment(RootCoordinator.self) private var coordinator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
#if os(iOS)
            if horizontalSizeClass == .compact {
                compactShell
            } else {
                splitShell
            }
#else
            splitShell
#endif
        }
        .overlay(alignment: .bottom) {
            if !coordinator.connectivityMonitor.isConnected {
                offlineBanner
            }
        }
        // The animation lives on this always-present container, not on the banner: the
        // banner is inserted/removed by the condition above, so an `.animation` attached
        // to it would have no transaction to drive its insertion transition.
        .animation(.spring(duration: 0.3), value: coordinator.connectivityMonitor.isConnected)
        .settingsSheet()
    }

    private var offlineBanner: some View {
        Label("No Internet Connection", systemImage: "wifi.slash")
            .font(.footnote.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassCapsule()
            .padding(.bottom, 8)
            // Reduce Motion swaps the upward slide for a plain fade.
            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
    }

#if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var compactShell: some View {
        // @Bindable enables @Observable property observation during body evaluation,
        // so programmatic changes to coordinator.selectedSection (e.g. from showTransactions())
        // correctly trigger a TabView re-render. A plain Binding closure would bypass tracking.
        @Bindable var coordinator = coordinator
        return TabView(selection: $coordinator.selectedSection) {
            ForEach(RootCoordinator.AppSection.primary) { section in
                Tab(value: section) {
                    NavigationStack {
                        AppSectionView(section: section)
                    }
                } label: {
                    Label(section.title, systemImage: section.systemImage)
                }
            }

            // Dedicated, separated search pill that morphs into a full-screen transaction
            // search field (iOS 26 `Tab(role: .search)`). Shown only in the Transactions
            // context: while the Transactions tab is selected, or while the search surface
            // derived from it is active. Closing search routes back to the Transactions
            // list (see `TransactionSearchView`).
            if coordinator.selectedSection == .transactions || coordinator.selectedSection == .search {
                Tab(value: RootCoordinator.AppSection.search, role: .search) {
                    NavigationStack {
                        TransactionSearchView()
                    }
                }
            }
        }
    }
#endif

    private var splitShell: some View {
        NavigationSplitView {
            sidebarList
            .navigationTitle("Budget Buddy")
        } detail: {
            NavigationStack {
                AppSectionView(section: coordinator.selectedSection)
            }
        }
    }

    private var sidebarList: some View {
        // Native list selection drives the highlight (no manual row background).
        // `selectedSection` is non-optional, so bridge it to the optional binding
        // List expects on iOS, ignoring deselection to keep a section always active.
        List(selection: selectedSectionBinding) {
            ForEach(RootCoordinator.AppSection.sidebar) { section in
                Label(section.title, systemImage: section.systemImage)
                    .tag(section)
            }
        }
        // Settings isn't a sidebar row; the profile button keeps it reachable from
        // the split-view layout regardless of which detail section is selected.
        .toolbar {
            profileToolbarItems { coordinator.isPresentingSettings = true }
        }
    }

    private var selectedSectionBinding: Binding<RootCoordinator.AppSection?> {
        Binding(
            get: { coordinator.selectedSection },
            set: { if let section = $0 { coordinator.selectedSection = section } }
        )
    }
}

#Preview {
    let _ = Container.registerMocks()
    AppShellView()
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}
