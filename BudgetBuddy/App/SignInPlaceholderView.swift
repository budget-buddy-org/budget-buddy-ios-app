import SwiftUI

struct SignInPlaceholderView: View {
    @Environment(RootCoordinator.self) private var coordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Budget Buddy")
                .font(.largeTitle.weight(.semibold))

            Text("Phase 0 establishes the native app shell and authenticated root structure. OIDC integration lands in Phase 1.")
                .font(.body)
                .foregroundStyle(.secondary)

            if let dependencies = coordinator.dependencies {
                VStack(alignment: .leading, spacing: 8) {
                    Label(dependencies.supportedPlatformsDescription, systemImage: "ipad.and.iphone")
                    Label("iOS \(dependencies.deploymentTargets.iOS)", systemImage: "iphone")
                    Label("macOS \(dependencies.deploymentTargets.macOS)", systemImage: "desktopcomputer")
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }

            Button("Enter App Shell") {
                coordinator.showAuthenticatedShell()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: 480, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }
}
