import SwiftUI

/// Trailing toolbar items for the account/profile entry point: a fixed spacer that
/// detaches the profile button into its own glass group, followed by the circular
/// profile button itself. Pages append this at the end of their own `.toolbar` so
/// the button renders last (right-most), separated from the page's actions —
/// mirroring the account-avatar pattern in apps like Apple Invites.
@ToolbarContentBuilder
func profileToolbarItems(action: @escaping () -> Void) -> some ToolbarContent {
    ToolbarSpacer(.fixed, placement: .primaryAction)
    ToolbarItem(placement: .primaryAction) {
        Button(action: action) {
            // System renders the symbol as a circular glass button.
            Label("Settings", systemImage: "person.crop.circle")
        }
        .accessibilityIdentifier(AID.Settings.profileButton)
    }
}

private struct SettingsSheetModifier: ViewModifier {
    @Environment(RootCoordinator.self) private var coordinator

    func body(content: Content) -> some View {
        @Bindable var coordinator = coordinator
        content.sheet(isPresented: $coordinator.isPresentingSettings) {
            NavigationStack {
                SettingsRootView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { coordinator.isPresentingSettings = false }
                        }
                    }
            }
        }
    }
}

extension View {
    /// Presents Settings as a sheet driven by `RootCoordinator.isPresentingSettings`.
    /// Apply once near the shell; trigger it from `profileToolbarItems`.
    func settingsSheet() -> some View {
        modifier(SettingsSheetModifier())
    }
}
