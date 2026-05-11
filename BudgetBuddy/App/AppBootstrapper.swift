import Foundation
import FactoryKit

protocol AppBootstrapping: Sendable {
    func bootstrap() async throws -> AppDependencies
}

struct AppBootstrapper: AppBootstrapping {
    func bootstrap() async throws -> AppDependencies {
        let config = try Container.shared.runtimeEnvironmentStore().load()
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
