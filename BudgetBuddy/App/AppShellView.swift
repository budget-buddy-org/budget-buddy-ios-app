import SwiftUI
import FactoryKit

struct AppShellView: View {

    @Environment(RootCoordinator.self) private var coordinator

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
    }

    private var offlineBanner: some View {
        Label("No Internet Connection", systemImage: "wifi.slash")
            .font(.footnote.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassCapsule()
            .padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .animation(.spring(duration: 0.3), value: coordinator.connectivityMonitor.isConnected)
    }

#if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var compactShell: some View {
        // @Bindable enables @Observable property observation during body evaluation,
        // so programmatic changes to coordinator.selectedSection (e.g. from showTransactions())
        // correctly trigger a TabView re-render. A plain Binding closure would bypass tracking.
        @Bindable var coordinator = coordinator
        return TabView(selection: $coordinator.selectedSection) {
            ForEach(RootCoordinator.AppSection.allCases) { section in
                NavigationStack {
                    AppSectionView(section: section)
                }
                .tabItem {
                    Label(section.title, systemImage: section.systemImage)
                }
                .tag(section)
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

#if os(iOS)
    private var sidebarList: some View {
        List {
            ForEach(RootCoordinator.AppSection.allCases) { section in
                Button {
                    coordinator.selectedSection = section
                } label: {
                    Label(section.title, systemImage: section.systemImage)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .listRowBackground(
                    coordinator.selectedSection == section ? Color.accentColor.opacity(0.14) : Color.clear
                )
                .accessibilityAddTraits(coordinator.selectedSection == section ? [.isSelected] : [])
            }
        }
    }
#else
    private var sidebarList: some View {
        @Bindable var coordinator = coordinator
        return List(RootCoordinator.AppSection.allCases, selection: $coordinator.selectedSection) { section in
            Label(section.title, systemImage: section.systemImage)
                .tag(section)
        }
    }
#endif
}

#Preview {
    let _ = Container.registerMocks()
    AppShellView()
        .environment(RootCoordinator(connectivityMonitor: MockConnectivityMonitor()))
}
