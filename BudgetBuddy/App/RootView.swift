import BudgetBuddyShared
import BudgetBuddySharedUI
import SwiftUI

struct RootView: View {
    @State private var coordinator = RootCoordinator()
    @AppStorage("colorSchemePreference") private var colorSchemeRaw: String = ColorSchemePreference.system.rawValue

    private var colorScheme: ColorScheme? {
        (ColorSchemePreference(rawValue: colorSchemeRaw) ?? .system).swiftUIColorScheme
    }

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
                case .authenticated, .demo:
                    AppShellView()
                }
            }
        }
        .environment(coordinator)
        .preferredColorScheme(colorScheme)
        .onOpenURL { url in
            guard let link = DeepLink(url: url) else { return }
            coordinator.handle(link)
        }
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
