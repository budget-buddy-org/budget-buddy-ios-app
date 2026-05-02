# Infrastructure/Auth

OIDC-based authentication: sign-in, sign-out, token storage, and session restoration.

## Files

| File | Purpose |
|------|---------|
| `AuthCoordinator.swift` | Protocol defining the auth contract (`configure`, `restoreSession`, `signIn`, `signOut`, `validAccessToken`, `handleUnauthorizedResponse`) + `AuthState` enum + `OIDCAuthCoordinator` live implementation |
| `OIDCModels.swift` | Codable models for OIDC discovery, token responses, and JWT parsing |
| `TokenStore.swift` | Protocol + `KeychainTokenStore` — persists access/refresh tokens securely in the system Keychain |

## Flow

1. `AppBootstrapper` calls `authCoordinator.configure(with:)` with the runtime config (issuer, client ID, scopes).
2. `authCoordinator.restoreSession()` checks the Keychain for a valid refresh token and silently refreshes if needed.
3. `RootCoordinator.signIn()` calls `authCoordinator.signIn()` which launches the system browser (`ASWebAuthenticationSession` on iOS, `ASWebAuthenticationSession` on macOS) for the OIDC authorization code + PKCE flow.
4. On every API request, `AuthenticatedContractsClient` calls `authCoordinator.validAccessToken()` which returns a fresh token (auto-refreshing if expired).
5. On 401, `authCoordinator.handleUnauthorizedResponse()` attempts one token refresh; if it fails, `RootCoordinator` transitions `sessionState` to `.sessionExpired`.
