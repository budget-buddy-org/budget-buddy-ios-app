# Infrastructure/API

Authenticated HTTP transport and error handling.

## Files

| File | Purpose |
|------|---------|
| `AuthenticatedContractsClient.swift` | Protocol + live implementation that injects a Bearer token into every request; delegates to the generated `BudgetBuddyContracts` API types |
| `AppError.swift` | `AppError` enum (`transport`, `problem`, `unauthorized`, `authentication`, `configuration`) + `ErrorMapper` that converts raw `ErrorResponse` values into typed `AppError` cases |

## Key types

**`AuthenticatedContractsClient`** — the single HTTP entry point for all feature repositories. It calls `authCoordinator.validAccessToken()` before each request and handles 401s by triggering `authCoordinator.handleUnauthorizedResponse()`.

**`AppError`** — conforms to `Error`, `LocalizedError`, `Sendable`, and `Equatable`. Feature models store it directly in `ViewState.error(AppError)` so views can branch on `.isTransport` to show "Service Unavailable" vs structured API error messaging.

**`ErrorMapper`** — a `nonisolated struct` with a single `map(_ error: Error) -> AppError` method. Repositories call this in every `catch` block.
