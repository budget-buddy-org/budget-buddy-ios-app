import Foundation

nonisolated struct AppRuntimeConfig: Sendable, Equatable {
    let apiBaseURL: URL
    let oidcIssuer: URL
    let oidcClientID: String
    let oidcScopes: String
    let callbackScheme: String
}
