import Foundation

struct AppBootstrapper {
    func bootstrap() async -> AppDependencies {
        AppDependencies.bootstrapDefault()
    }
}
