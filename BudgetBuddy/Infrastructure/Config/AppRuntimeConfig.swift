import Foundation

nonisolated struct AppRuntimeConfig: Sendable, Equatable {
    let apiBaseURL: URL
    let oidcIssuer: URL
    let oidcClientID: String
    let oidcScopes: String
    let callbackScheme: String

    static let placeholder = AppRuntimeConfig(
        apiBaseURL: URL(string: "http://invalid.invalid")!,
        oidcIssuer: URL(string: "http://invalid.invalid")!,
        oidcClientID: "",
        oidcScopes: "openid profile email offline_access",
        callbackScheme: "budgetbuddy"
    )
}
