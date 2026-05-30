import AuthenticationServices
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif
import CryptoKit
import Foundation
import OSLog

nonisolated protocol AuthCoordinator: AnyObject, Sendable {
    var state: AuthState { get async }
    func configure(with config: AppRuntimeConfig) async
    func restoreSession() async throws -> AuthState
    func signIn() async throws
    func signOut() async
    func validAccessToken() async throws -> String?
    func handleUnauthorizedResponse() async -> Bool
}

nonisolated enum AuthCoordinatorError: LocalizedError, Sendable {
    case missingConfig
    case invalidCallback
    case missingCode
    case sessionExpired
    case unsupportedResponse
    case refreshRejected(reason: String)

    var errorDescription: String? {
        switch self {
        case .missingConfig:
            "Authentication configuration is missing."
        case .invalidCallback:
            "Authentication callback URL is invalid."
        case .missingCode:
            "Authorization response did not include a code."
        case .sessionExpired:
            "Your session has expired. Please sign in again."
        case .unsupportedResponse:
            "Authentication response was not supported."
        case .refreshRejected(let reason):
            "Token refresh was rejected by the server: \(reason)"
        }
    }
}

actor OIDCAuthCoordinator: AuthCoordinator {
    private let tokenStore: TokenStore
    private var runtimeConfig: AppRuntimeConfig?
    private var discoveryDocument: OIDCDiscoveryDocument?
    private var session: AuthSession?
    private var refreshTask: Task<AuthSession?, Error>?
    private var stateStorage: AuthState = .signedOut

    // Bypass the system proxy so macOS sandbox doesn't block loopback proxy connections
    private let urlSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.connectionProxyDictionary = [:]
        return URLSession(configuration: config)
    }()

    init(tokenStore: TokenStore) {
        self.tokenStore = tokenStore
    }

    var state: AuthState {
        get async { stateStorage }
    }

    func configure(with config: AppRuntimeConfig) async {
        if let runtimeConfig,
           runtimeConfig.oidcIssuer != config.oidcIssuer || runtimeConfig.oidcClientID != config.oidcClientID {
            discoveryDocument = nil
        }
        runtimeConfig = config
    }

    func restoreSession() async throws -> AuthState {
        guard runtimeConfig != nil else {
            throw AuthCoordinatorError.missingConfig
        }

        session = try tokenStore.loadSession()

        guard let session else {
            Logger.core.debug("restoreSession: no stored session")
            stateStorage = .signedOut
            return stateStorage
        }

        if isSessionValid(session) {
            Logger.core.debug("restoreSession: session valid, signed in")
            stateStorage = .signedIn
            return stateStorage
        }

        Logger.core.debug("restoreSession: session expired, attempting refresh")
        if try await refreshSessionIfPossible() != nil {
            stateStorage = .signedIn
        } else {
            Logger.core.error("restoreSession: refresh failed, session cleared")
            try? tokenStore.clearSession()
            self.session = nil
            stateStorage = .sessionExpired
        }

        return stateStorage
    }

    func signIn() async throws {
        guard let config = runtimeConfig else {
            throw AuthCoordinatorError.missingConfig
        }

        Logger.core.debug("signIn: starting OIDC flow")
        stateStorage = .signingIn
        let discovery = try await fetchDiscoveryDocument(for: config)
        discoveryDocument = discovery

        let verifier = PKCECodePair.generate()
        let redirectURL = URL(string: "\(config.callbackScheme)://auth/callback")!
        let requestState = UUID().uuidString

        var components = URLComponents(url: discovery.authorizationEndpoint, resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: config.oidcClientID),
            URLQueryItem(name: "redirect_uri", value: redirectURL.absoluteString),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: config.oidcScopes),
            URLQueryItem(name: "code_challenge", value: verifier.challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: requestState),
            URLQueryItem(name: "prompt", value: "select_account"),
        ]

        guard let authorizationURL = components?.url else {
            stateStorage = .signedOut
            throw AuthCoordinatorError.invalidCallback
        }

        let callbackURL = try await WebAuthenticationSession.signIn(
            url: authorizationURL,
            callbackScheme: config.callbackScheme
        )

        guard let responseComponents = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false),
              let code = responseComponents.queryItems?.first(where: { $0.name == "code" })?.value
        else {
            stateStorage = .signedOut
            throw AuthCoordinatorError.missingCode
        }

        let returnedState = responseComponents.queryItems?.first(where: { $0.name == "state" })?.value
        guard returnedState == requestState else {
            stateStorage = .signedOut
            throw AuthCoordinatorError.invalidCallback
        }

        let tokenResponse = try await exchangeAuthorizationCode(
            code: code,
            verifier: verifier.verifier,
            redirectURL: redirectURL,
            config: config,
            discovery: discovery
        )

        let session = makeSession(from: tokenResponse)
        try tokenStore.saveSession(session)
        self.session = session
        stateStorage = .signedIn
        Logger.core.info("signIn: signed in successfully")
    }

    func signOut() async {
        try? tokenStore.clearSession()
        session = nil
        stateStorage = .signedOut
        Logger.core.info("signOut: session cleared")
    }

    func validAccessToken() async throws -> String? {
        guard runtimeConfig != nil else {
            throw AuthCoordinatorError.missingConfig
        }

        guard let session else {
            return nil
        }

        if isSessionValid(session) {
            Logger.core.debug("validAccessToken: token still valid")
            return session.accessToken
        }

        Logger.core.debug("validAccessToken: token expired, refreshing")
        guard let refreshed = try await refreshSessionIfPossible() else {
            Logger.core.error("validAccessToken: refresh failed, session expired")
            try? tokenStore.clearSession()
            self.session = nil
            stateStorage = .sessionExpired
            throw AuthCoordinatorError.sessionExpired
        }

        stateStorage = .signedIn
        return refreshed.accessToken
    }

    func handleUnauthorizedResponse() async -> Bool {
        do {
            let refreshed = try await refreshSessionIfPossible() != nil
            Logger.core.debug("handleUnauthorizedResponse: refreshed=\(refreshed)")
            return refreshed
        } catch {
            Logger.core.error("handleUnauthorizedResponse: refresh threw \(error.localizedDescription), session already cleared")
            return false
        }
    }

    private func refreshSessionIfPossible() async throws -> AuthSession? {
        guard let current = session, let refreshToken = current.refreshToken, let config = runtimeConfig else {
            return nil
        }

        if let refreshTask {
            Logger.core.debug("refreshSession: coalescing with existing refresh task")
            return try await refreshTask.value
        }

        Logger.core.debug("refreshSession: starting token refresh")
        let task = Task<AuthSession?, Error> {
            do {
                let discovery = try await self.fetchDiscoveryDocument(for: config)
                let response = try await self.refreshToken(
                    refreshToken: refreshToken,
                    config: config,
                    discovery: discovery
                )
                let session = self.makeSession(from: response, refreshTokenFallback: refreshToken)
                try self.tokenStore.saveSession(session)
                return session
            } catch AuthCoordinatorError.refreshRejected(let reason) {
                Logger.core.error("refreshSession: IdP permanently rejected token (\(reason)), clearing session")
                try? self.tokenStore.clearSession()
                self.session = nil
                self.stateStorage = .sessionExpired
                throw AuthCoordinatorError.sessionExpired
            }
        }

        refreshTask = task
        defer { refreshTask = nil }

        let refreshed = try await task.value
        session = refreshed
        return refreshed
    }

    private func fetchDiscoveryDocument(for config: AppRuntimeConfig) async throws -> OIDCDiscoveryDocument {
        if let discoveryDocument {
            Logger.core.debug("discovery: using cached document")
            return discoveryDocument
        }

        let discoveryURL = config.oidcIssuer.appending(path: ".well-known/openid-configuration")
        Logger.core.debug("discovery: fetching from \(discoveryURL.absoluteString)")
        let (data, _) = try await urlSession.data(from: discoveryURL)
        let document = try JSONDecoder().decode(OIDCDiscoveryDocument.self, from: data)
        discoveryDocument = document
        return document
    }

    private func exchangeAuthorizationCode(
        code: String,
        verifier: String,
        redirectURL: URL,
        config: AppRuntimeConfig,
        discovery: OIDCDiscoveryDocument
    ) async throws -> OIDCTokenResponse {
        Logger.core.debug("tokenExchange: exchanging authorization code")
        var request = URLRequest(url: discovery.tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = formEncoded([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirectURL.absoluteString,
            "client_id": config.oidcClientID,
            "code_verifier": verifier,
        ])
        let (data, response) = try await urlSession.data(for: request)
        if let httpResponse = response as? HTTPURLResponse, !(200..<300).contains(httpResponse.statusCode) {
            let oidcError = try? JSONDecoder().decode(OIDCErrorResponse.self, from: data)
            let reason = oidcError?.error ?? "http_\(httpResponse.statusCode)"
            Logger.core.error("tokenExchange: HTTP \(httpResponse.statusCode), error=\(reason)")
            throw AuthCoordinatorError.refreshRejected(reason: reason)
        }
        return try JSONDecoder().decode(OIDCTokenResponse.self, from: data)
    }

    private func refreshToken(
        refreshToken: String,
        config: AppRuntimeConfig,
        discovery: OIDCDiscoveryDocument
    ) async throws -> OIDCTokenResponse {
        Logger.core.debug("tokenRefresh: requesting new tokens")
        var request = URLRequest(url: discovery.tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = formEncoded([
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": config.oidcClientID,
        ])
        let (data, response) = try await urlSession.data(for: request)
        if let httpResponse = response as? HTTPURLResponse, !(200..<300).contains(httpResponse.statusCode) {
            let oidcError = try? JSONDecoder().decode(OIDCErrorResponse.self, from: data)
            let reason = oidcError?.error ?? "http_\(httpResponse.statusCode)"
            Logger.core.error("tokenRefresh: HTTP \(httpResponse.statusCode), error=\(reason)")
            throw AuthCoordinatorError.refreshRejected(reason: reason)
        }
        return try JSONDecoder().decode(OIDCTokenResponse.self, from: data)
    }

    private func makeSession(from response: OIDCTokenResponse, refreshTokenFallback: String? = nil) -> AuthSession {
        let expiresAt = response.expiresIn.map { Date().addingTimeInterval(TimeInterval($0)) }
        return AuthSession(
            accessToken: response.accessToken,
            refreshToken: response.refreshToken ?? refreshTokenFallback,
            idToken: response.idToken,
            tokenType: response.tokenType,
            expiresAt: expiresAt
        )
    }

    private func isSessionValid(_ session: AuthSession) -> Bool {
        guard let expiresAt = session.expiresAt else {
            return true
        }
        return expiresAt.timeIntervalSinceNow > 30
    }

    private func formEncoded(_ values: [String: String]) -> Data? {
        let string = values
            .map { key, value in
                "\(percentEncode(key))=\(percentEncode(value))"
            }
            .sorted()
            .joined(separator: "&")
        return string.data(using: .utf8)
    }

    private func percentEncode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed.subtracting(.init(charactersIn: "+&="))) ?? value
    }
}

private nonisolated struct PKCECodePair {
    let verifier: String
    let challenge: String

    static func generate() -> PKCECodePair {
        let verifier = UUID().uuidString.replacingOccurrences(of: "-", with: "") + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let digest = SHA256.hash(data: Data(verifier.utf8))
        let challenge = Data(digest).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return PKCECodePair(verifier: verifier, challenge: challenge)
    }
}

private enum WebAuthenticationSession {
    @MainActor
    static func signIn(url: URL, callbackScheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: callbackScheme) { callbackURL, error in
                if let callbackURL {
                    continuation.resume(returning: callbackURL)
                } else if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(throwing: AuthCoordinatorError.unsupportedResponse)
                }
            }
            session.presentationContextProvider = PresentationAnchorProvider.shared
            session.prefersEphemeralWebBrowserSession = false
            session.start()
        }
    }
}

@MainActor
private final class PresentationAnchorProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = PresentationAnchorProvider()

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
#if os(iOS)
        let scenes = UIApplication.shared.connectedScenes
        let windowScenes = scenes.compactMap { $0 as? UIWindowScene }
        let windows = windowScenes.flatMap { $0.windows }
        if let keyWindow = windows.first(where: { $0.isKeyWindow }) {
            return keyWindow
        }

        if let windowScene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first {
            return ASPresentationAnchor(windowScene: windowScene)
        }

        preconditionFailure("No UIWindowScene available for ASWebAuthenticationSession presentation.")
#elseif os(macOS)
        NSApplication.shared.windows.first ?? ASPresentationAnchor()
#else
        ASPresentationAnchor()
#endif
    }
}
