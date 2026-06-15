import BudgetBuddyShared
import BudgetBuddySharedUI
import FactoryKit
import SwiftUI

struct RootView: View {
    @State private var coordinator = RootCoordinator()
    @State private var lockCoordinator = AppLockCoordinator()
    @State private var userPreferencesStore = Container.shared.userPreferencesStore()
    @AppStorage("colorSchemePreference") private var colorSchemeRaw: String = ColorSchemePreference.system.rawValue
    @Environment(\.scenePhase) private var scenePhase
    @State private var backgroundedAt: Date?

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
                        .overlay {
                            if lockCoordinator.isLocked {
                                AppLockView()
                                    .environment(lockCoordinator)
                            }
                        }
                }
            }
        }
        .environment(coordinator)
        .environment(lockCoordinator)
        .environment(userPreferencesStore)
        .preferredColorScheme(colorScheme)
        .onOpenURL { url in
            guard let link = DeepLink(url: url) else { return }
            coordinator.handle(link)
        }
        .task {
            await coordinator.start()
            coordinator.consumeStagedAppIntentHandoffIfNeeded()
            lockOnAuthenticatedLaunch()
            if coordinator.sessionState == .authenticated {
                await userPreferencesStore.loadIfNeeded()
            }
        }
        .onChange(of: coordinator.sessionState) { _, newState in
            switch newState {
            case .authenticated:
                coordinator.consumeStagedAppIntentHandoffIfNeeded()
                lockOnAuthenticatedLaunch()
                Task { await userPreferencesStore.loadIfNeeded() }
            case .demo:
                coordinator.consumeStagedAppIntentHandoffIfNeeded()
                lockOnAuthenticatedLaunch()
            case .signedOut, .sessionExpired:
                userPreferencesStore.clear()
            case .signingIn:
                break
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .background, .inactive:
                if case .ready = coordinator.bootstrapPhase,
                   coordinator.sessionState == .authenticated || coordinator.sessionState == .demo {
                    backgroundedAt = Date()
                }
            case .active:
                coordinator.consumeStagedAppIntentHandoffIfNeeded()
                if let bg = backgroundedAt {
                    backgroundedAt = nil
                    if lockCoordinator.shouldLockAfterBackground(since: bg) {
                        lockCoordinator.lockIfEnabled()
                        Task { await lockCoordinator.tryBiometricAuth() }
                    }
                }
            @unknown default:
                break
            }
        }
    }

    private func lockOnAuthenticatedLaunch() {
        lockCoordinator.lockIfEnabled()
        if lockCoordinator.isLocked {
            Task { await lockCoordinator.tryBiometricAuth() }
        }
    }
}

#Preview("Launching") {
    LaunchScreenView()
}

#Preview("Root Flow") {
    RootView()
}
