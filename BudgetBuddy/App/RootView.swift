import SwiftUI

struct RootView: View {
    @State private var coordinator = RootCoordinator()

    var body: some View {
        Group {
            switch coordinator.bootstrapPhase {
            case .launching:
                LaunchScreenView()
            case .failed(let message):
                FeaturePlaceholderView(title: "Bootstrap Failed", message: message)
            case .ready:
                switch coordinator.sessionState {
                case .signedOut, .signingIn, .sessionExpired:
                    SignInPlaceholderView()
                case .authenticated:
                    AppShellView()
                }
            }
        }
        .environment(coordinator)
        .task {
            await coordinator.start()
        }
    }
}

#Preview("Launching") {
    LaunchScreenView()
}

#Preview("Root Flow") {
    RootView()
}
