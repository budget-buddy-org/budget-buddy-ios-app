import SwiftUI

struct SettingsRootView: View {
    @Environment(RootCoordinator.self) private var coordinator

    var body: some View {
        FeaturePlaceholderView(
            title: "Settings",
            message: "Phase 5 will add native settings, resilience controls, and sign-out polish."
        ) {
            Button("Return To Sign-In Shell") {
                coordinator.showUnauthenticatedFlow()
            }
            .buttonStyle(.bordered)
        }
    }
}
