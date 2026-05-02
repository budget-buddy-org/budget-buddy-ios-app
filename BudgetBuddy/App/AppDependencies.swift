import Foundation

struct AppDependencies: Sendable {
    let appName: String
    let supportedPlatformsDescription: String
    let deploymentTargets: DeploymentTargets

    static func bootstrapDefault() -> AppDependencies {
        AppDependencies(
            appName: "Budget Buddy",
            supportedPlatformsDescription: "iPhone, iPad, and macOS",
            deploymentTargets: DeploymentTargets(iOS: "26.2", macOS: "15.7")
        )
    }
}

struct DeploymentTargets: Sendable {
    let iOS: String
    let macOS: String
}
