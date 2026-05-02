import Foundation

struct AppDependencies: Sendable {
    let runtimeConfig: AppRuntimeConfig
    let initialAuthState: AuthState

    static func bootstrap(config: AppRuntimeConfig, initialAuthState: AuthState) -> AppDependencies {
        AppDependencies(
            runtimeConfig: config,
            initialAuthState: initialAuthState
        )
    }
}
