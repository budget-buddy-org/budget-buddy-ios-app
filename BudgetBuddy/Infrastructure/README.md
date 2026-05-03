# Infrastructure

Cross-cutting services that underpin all features. Each subdirectory is self-contained; features depend on the protocols defined here, not on concrete types directly.

## Subdirectories

| Directory | Purpose |
|-----------|---------|
| [`API/`](API/README.md) | Authenticated HTTP client, `AppError` enum, `ErrorMapper` |
| [`Auth/`](Auth/README.md) | OIDC sign-in/sign-out, token persistence, session restoration |
| [`Config/`](Config/README.md) | Reads API base URL and OIDC settings from the app bundle / xcconfig-backed Info.plist |
| [`Connectivity/`](Connectivity/) | `NWPathMonitor`-based online/offline detection |
| [`Preferences/`](Preferences/) | `UserDefaults`-backed storage for user preferences (theme) |
| [`Repositories/`](Repositories/README.md) | Data access layer — wraps generated API contracts into typed domain calls |

## Dependency wiring

All concrete types are registered as FactoryKit singletons in [`App/AppContainer.swift`](../App/AppContainer.swift). Features resolve them via `Container.shared` and accept injected overrides in their `init` for testing.

## Error propagation

`ErrorMapper` converts the generated `ErrorResponse` type into `AppError`:
- `.transport(String)` — network-level failure (no server response)
- `.problem(Problem)` — structured RFC 9457 error from the server
- `.unauthorized` — 401 response (triggers session expiry flow)

All repository methods throw `AppError`. Feature models store it in `ViewState.error(AppError)` so views can display context-appropriate messaging.
