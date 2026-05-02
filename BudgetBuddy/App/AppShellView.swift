import SwiftUI

struct AppShellView: View {
    
    @Environment(RootCoordinator.self) private var coordinator
    
    private var selectedSectionBinding: Binding<RootCoordinator.AppSection> {
        Binding(
            get: { coordinator.selectedSection },
            set: { coordinator.selectedSection = $0 }
        )
    }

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
    }

#if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var compactShell: some View {
        TabView(selection: selectedSectionBinding) {
            ForEach(RootCoordinator.AppSection.allCases) { section in
                AppSectionView(section: section)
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
        List(RootCoordinator.AppSection.allCases, selection: selectedSectionBinding) { section in
            Label(section.title, systemImage: section.systemImage)
                .tag(section)
        }
    }
#endif
}
