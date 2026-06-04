# BudgetBuddy — Agent Guide

## Project Summary

BudgetBuddy is a native SwiftUI app (iPhone, iPad, macOS) that is the native client counterpart to `budget-buddy-web-app`. The backend API surface is defined in `budget-buddy-contracts` (OpenAPI). The app is past Phase 3 of a 5-phase build plan; see `Docs/05-tasks-backlog.md` for open items.

---

## Repository Layout

```
BudgetBuddy/
├── BudgetBuddy/            # Main app target
│   ├── App/                # Entry point, root coordinator, bootstrap wiring
│   ├── Features/           # One folder per product area
│   │   ├── Dashboard/
│   │   ├── Transactions/
│   │   ├── Categories/
│   │   └── Settings/
│   ├── Infrastructure/     # All network, auth, config, persistence concerns
│   │   ├── API/            # AuthenticatedContractsClient, AppError
│   │   ├── Auth/           # OIDCAuthCoordinator, TokenStore, OIDCModels
│   │   ├── Config/         # AppRuntimeConfig, ConfigService, RuntimeEnvironmentStore
│   │   ├── Connectivity/   # ConnectivityMonitor (NWPathMonitor)
│   │   ├── Preferences/    # PreferencesStore (UserDefaults-backed)
│   │   ├── Repositories/   # TransactionsRepository, CategoriesRepository, DashboardRepository
│   │   └── Logging/        # OSLog category extensions
│   ├── SharedUI/           # Reusable views (AppSectionView, FeaturePlaceholderView, …)
│   └── Mocks/              # MockData + MockRepositories for previews/tests
├── BudgetBuddyTests/
├── BudgetBuddyUITests/
├── Config/                 # Build configuration / xcconfig files
├── Docs/                   # Architecture and planning documents (read these first)
│   ├── 01-overview.md
│   ├── 02-swiftui-architecture.md
│   ├── 03-migration-plan.md
│   ├── 04-screen-mapping.md
│   └── 05-tasks-backlog.md
└── TestFlight/             # TestFlight release notes
```

---

## Architecture

### Dependency Injection — FactoryKit

All shared services and repositories are registered as singletons in `AppContainer.swift` (`Container` extension). Never construct infrastructure services directly in views or feature models — resolve them through `Container.shared.*()`.

Key registrations:
| Factory key | Type | Notes |
|---|---|---|
| `configService` | `ConfigService` | reads `BundleConfigService` (plist) |
| `runtimeEnvironmentStore` | `RuntimeEnvironmentStore` | wraps config + UserDefaults override |
| `tokenStore` | `TokenStore` | Keychain-backed |
| `authCoordinator` | `AuthCoordinator` | `OIDCAuthCoordinator` (actor) |
| `appRuntimeConfig` | `AppRuntimeConfig` | resolved lazily from the store |
| `authenticatedContractsClient` | `AuthenticatedContractsClient` | injects bearer token, retries on 401 |
| `categoriesRepository` | `CategoriesRepository` | |
| `transactionsRepository` | `TransactionsRepository` | |
| `dashboardRepository` | `DashboardRepository` | aggregates transactions client-side (no backend endpoint yet) |
| `preferencesStore` | `PreferencesStore` | appearance / UX prefs |
| `connectivityMonitor` | `ConnectivityMonitor` | `NWPathMonitor` wrapper |

### Bootstrap Sequence (`AppBootstrapper`)

1. Load runtime config via `RuntimeEnvironmentStore`
2. Configure `AuthCoordinator` with OIDC settings
3. Attempt session restore; fall back to `.signedOut` / `.sessionExpired`
4. Return `AppDependencies` to `RootCoordinator` which picks the root scene

### Auth (`OIDCAuthCoordinator`)

- Swift `actor`; thread-safe by construction
- PKCE authorization code flow via `ASWebAuthenticationSession`
- Tokens stored in Keychain (`KeychainTokenStore`)
- Deduplicates concurrent refresh calls into a single `Task`
- `handleUnauthorizedResponse()` called by `AuthenticatedContractsClient` on HTTP 401

### Data Access — Repositories

Repositories are the only entry point into the API from feature code. They own:
- pagination (zero-based `page`, contract-capped `size`)
- cache invalidation
- optimistic mutations (e.g., transaction delete)

`DashboardRepository` aggregates paginated transactions client-side because no backend summary endpoint exists. Fetch is bounded (≤ 10 pages × 200 items) — do not remove that cap.

### API / Contracts

- API models come from the Swift package in `budget-buddy-contracts/Sources/BudgetBuddyContracts/`
- Errors are RFC 9457 problem details, mapped to `AppError` in `Infrastructure/API/AppError.swift`
- Amounts are **integer minor units** throughout — always convert before display, always convert back before writes

---

## Feature Screens

| Screen | FeatureModel | Root view |
|---|---|---|
| Dashboard | `DashboardFeatureModel` | `DashboardRootView` |
| Transactions | `TransactionsFeatureModel` | `TransactionsRootView` |
| Categories | `CategoriesFeatureModel` | `CategoriesRootView` |
| Settings | — | `SettingsRootView` |

Navigation model:
- **iPhone**: `TabView` (Dashboard / Transactions / Categories / Settings)
- **iPad / macOS**: `NavigationSplitView`
- Sheets / full-screen covers for add/edit flows and transaction filters

---

## Current Implementation Status (as of 2026-05-31)

Phases 0–3 are largely complete. Phase 4 (Dashboard) is mostly done with a few verification tasks open. Phase 5 has several items still open.

Open tasks (from `Docs/05-tasks-backlog.md`):
- [ ] Verify authenticated calls to categories/transactions succeed end-to-end
- [ ] Verify transaction amounts use minor units consistently
- [ ] Dashboard summary endpoint integration (blocked on backend)
- [ ] Dashboard accuracy verification and performance review
- [ ] Profile-link behavior from Settings
- [ ] Standardize success/error feedback patterns across features
- [ ] Accessibility review of primary flows
- [ ] Keep contracts alignment as the backend evolves

---

## Key Invariants — Do Not Break

1. **Minor units**: transaction amounts are always stored and sent as integers (cents, pence, etc.). Display helpers must divide; write helpers must multiply.
2. **No direct API calls from views** — all server access goes through repositories.
3. **FactoryKit for DI** — do not introduce a second service-locator or pass dependencies through the environment unless the existing FactoryKit pattern genuinely cannot support the use case.
4. **Dashboard aggregation cap** — `DashboardRepository` fetches at most 10 pages × 200 transactions. This is an intentional safety limit.
5. **Token refresh deduplication** — `OIDCAuthCoordinator` coalesces concurrent refresh calls into one `Task`. Do not bypass this with a second refresh path.
6. **Auth actor isolation** — `OIDCAuthCoordinator` is an `actor`; never store a mutable copy of its internal state outside the actor.

---

## Commit Message Convention

Prefix every commit with one or more brackets indicating the component (and optionally the platform and change type):

```
[Component] Short description
[fix][Component] Short description
[iOS][Component] Short description
[iOS][fix][Component] Short description
```

**Component tags** (pick the most specific):

| Tag | Use for |
|---|---|
| `[Dashboard]` | `Features/Dashboard/` |
| `[Transactions]` | `Features/Transactions/` |
| `[Categories]` | `Features/Categories/` |
| `[Settings]` | `Features/Settings/` |
| `[Auth]` | `Infrastructure/Auth/` |
| `[API]` | `Infrastructure/API/` |
| `[Core]` | Infrastructure, DI, bootstrap, repositories |
| `[UI]` | `SharedUI/`, design tokens, reusable components |
| `[Tests]` | `BudgetBuddyTests/`, `BudgetBuddyUITests/` |
| `[CI]` | `.github/`, `ci_scripts/`, build config |

**Platform tags** — add only when the change is platform-specific:

- `[iOS]` — iOS-only code path
- `[macOS]` — macOS-only code path

**Type tags** — add `[fix]` for bug fixes. Omit for features, refactors, and docs (the description conveys intent).

**Examples:**

```
[Transactions] Cache groupedTransactions as stored property
[fix][Transactions] Restore snapshot on delete failure
[iOS][Dashboard] Hide net-worth card on compact width
[fix][Core] Deduplicate concurrent token refresh calls
[UI] Add AppSectionView header style
[CI] Bump Xcode version to 16.3
```

**Multiple components:** If a commit touches more than one component, either pick the most general tag that covers all the changes (e.g. `[UI]` for a broad visual pass), or split the work into separate commits — one per component. Avoid stacking more than one component tag on a single commit line; a message like `[Nav][Dashboard][Charts][Categories][Transactions]` is a signal the commit should be split.

---

## Testing

- `BudgetBuddyTests/` — unit tests
- `BudgetBuddyUITests/` — UI tests
- `Mocks/MockRepositories.swift` and `Mocks/MockData.swift` are used for SwiftUI previews and unit tests; keep them in sync when model types change.

---

## Docs Quick-Reference

| Document | When to read |
|---|---|
| `Docs/01-overview.md` | Product behavior reference and API constraints |
| `Docs/02-swiftui-architecture.md` | Target architecture and layer responsibilities |
| `Docs/03-migration-plan.md` | Phase-by-phase plan and guiding decisions |
| `Docs/04-screen-mapping.md` | Web → native screen translation |
| `Docs/05-tasks-backlog.md` | Execution checklist; update when tasks complete |
