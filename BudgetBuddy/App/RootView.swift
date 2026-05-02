import SwiftUI

struct RootView: View {
    @State private var coordinator = RootCoordinator()

    var body: some View {
        Group {
            switch coordinator.bootstrapPhase {
            case .launching:
                LaunchScreenView()
            case .ready:
                switch coordinator.sessionState {
                case .unauthenticated:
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
