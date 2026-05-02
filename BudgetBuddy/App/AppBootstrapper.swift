import Foundation
import FactoryKit

protocol AppBootstrapping: Sendable {
    func bootstrap() async -> AppDependencies
}

struct AppBootstrapper: AppBootstrapping {
    func bootstrap() async -> AppDependencies {
        let config = Container.shared.appRuntimeConfig()
        let authCoordinator = Container.shared.authCoordinator()

        await authCoordinator.configure(with: config)

        let initialAuthState: AuthState
        do {
            initialAuthState = try await authCoordinator.restoreSession()
        } catch {
            initialAuthState = .signedOut
        }

        return AppDependencies.bootstrap(config: config, initialAuthState: initialAuthState)
    }
}
