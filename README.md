# BudgetBuddy — Native App

A SwiftUI multiplatform app (iOS, iPadOS, macOS) for the Budget Buddy personal finance product. It talks to the Budget Buddy REST API via generated Swift contracts and uses OIDC for authentication.

---

## Project layout

```
BudgetBuddy/
├── BudgetBuddy/              # Main app target
│   ├── App/                  # Entry point, coordinator, DI container, shell views
│   ├── Features/             # Screen-level feature modules
│   │   ├── Dashboard/        # Monthly summary, category breakdown, recent transactions
│   │   ├── Transactions/     # Paginated list, add/edit/delete, filters
│   │   ├── Categories/       # Paginated list, add/edit/delete
│   │   └── Settings/         # Theme, connectivity status, version, sign-out
│   ├── Infrastructure/       # Cross-cutting services and repositories
│   │   ├── API/              # Authenticated client, AppError, ErrorMapper
│   │   ├── Auth/             # OIDC flow, token store, session management
│   │   ├── Config/           # Runtime configuration (API URL, OIDC settings)
│   │   ├── Connectivity/     # NWPathMonitor-based offline detection
│   │   ├── Preferences/      # UserDefaults-backed user preferences
│   │   └── Repositories/     # Data access layer over generated contracts
│   └── SharedUI/             # Reusable view components
├── BudgetBuddyTests/         # Unit tests
├── BudgetBuddyUITests/       # UI tests
└── Docs/                     # Planning and architecture documents
```

---

## Architecture

**Navigation model:** `RootCoordinator` (a `@MainActor @Observable` class) owns session state, bootstrap phase, tab selection, and cross-feature navigation (e.g. dashboard drill-down into transactions). It is injected into the view hierarchy via `@Environment`.

**Dependency injection:** [FactoryKit](https://github.com/hmlongco/Factory) — all shared services and repositories are registered as singletons in `AppContainer.swift` (`Container` extension). Feature models resolve dependencies from `Container.shared` by default and accept injected overrides for testing.

**Feature model pattern:** Each feature has a `@MainActor @Observable` model class that owns `ViewState` (idle / loading / loaded / empty / error), drives a `@ViewBuilder` content switch in the root view, and holds sheet/editor state. Views are thin: they observe the model and forward user actions to it.

**Error handling:** Repositories throw `AppError` (mapped from generated `ErrorResponse` by `ErrorMapper`). Feature models store `ViewState.error(AppError)` so views can distinguish transport failures (server unreachable → "Service Unavailable" UI) from structured API errors.

**Concurrency:** `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`. Feature models run on the main actor. Computation-heavy aggregation (e.g. dashboard `buildSummary`) uses `nonisolated` free functions. Connectivity callbacks hop back to `@MainActor` via `Task { @MainActor in ... }`.

**Theme:** `ColorSchemePreference` is persisted to UserDefaults via `PreferencesStore`. `RootView` observes it through `@AppStorage` and applies `.preferredColorScheme(_:)` so changes propagate app-wide without requiring a restart.

---

## Targets

| Target | Description |
|--------|-------------|
| `BudgetBuddy` (iOS) | Primary iPhone / iPad build |
| `BudgetBuddy` (macOS) | Mac Catalyst or native macOS build |

---

## Running locally

1. Start the local deployment stack from [`budget-buddy-deployment`](../budget-buddy-deployment):
   `docker compose -f docker-compose.yml -f docker-compose.local.yml up -d`
2. Copy `Config/Development.sample.xcconfig` to `Config/Development.local.xcconfig`.
3. Fill in at minimum:
   - `BUDGET_BUDDY_API_BASE_URL = http://localhost`
   - `BUDGET_BUDDY_OIDC_ISSUER = http://localhost:8085`
   - `BUDGET_BUDDY_OIDC_CLIENT_ID = <native-zitadel-client-id>`
4. Register the native redirect URI `budgetbuddy://auth/callback` on the Zitadel native client.
5. Open `BudgetBuddy.xcodeproj` in Xcode 16+.
6. Select the `BudgetBuddy` scheme and a simulator or device.
7. Build and run (`⌘R`).

Runtime config is read from bundle values populated by the app target xcconfig chain. If required API or OIDC values are missing, the app fails bootstrap with a configuration error instead of silently falling back to obsolete localhost defaults.

---

## Docs

Planning and specification documents live in [`Docs/`](Docs/):

| File | Contents |
|------|----------|
| `01-overview.md` | Product behavior, API constraints, parity candidates |
| `02-swiftui-architecture.md` | Target SwiftUI architecture |
| `03-migration-plan.md` | Phased implementation plan |
| `04-screen-mapping.md` | Web-to-native screen mapping |
| `05-tasks-backlog.md` | Execution checklist (current completion status) |
