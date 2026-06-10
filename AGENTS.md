# BudgetBuddy — Agent Guide

## Project Summary

BudgetBuddy is a native SwiftUI app (iPhone, iPad, macOS) that is the native client counterpart to `budget-buddy-web-app`. The backend API surface is defined in `budget-buddy-contracts` (OpenAPI). The app is past Phase 3 of a 5-phase build plan; see `Docs/05-tasks-backlog.md` for open items.

---

## Repository Layout

```
BudgetBuddy/
├── Packages/               # Swift Package Manager modules
│   ├── BudgetBuddyShared/            # Shared domain logic for app and widgets
│   │   └── Sources/BudgetBuddyShared/
│   │       ├── AppIntentHandoff.swift
│   │       ├── AppLaunchPayloads.swift
│   │       ├── DeepLink.swift
│   │       ├── TimeRange.swift
│   │       ├── WidgetSnapshot.swift
│   │       ├── WidgetSnapshotStore.swift
│   │       └── TransactionAmountFormatter.swift
│   └── BudgetBuddySharedUI/          # Design system and reusable components
│       └── Sources/BudgetBuddySharedUI/
│           ├── TimeRange.swift
│           ├── TimeRangeMenu.swift
│           ├── CurrencyResolver.swift
│           ├── SchemaValidation.swift
│           ├── ScheduledBadge.swift
│           ├── Font+Rows.swift
│           ├── View+AppListStyle.swift
│           ├── View+GlassEffect.swift
│           ├── View+DestructiveConfirmation.swift
│           ├── AmountStyle.swift
│           ├── GlassGroup.swift
│           └── FeaturePlaceholderView.swift
├── BudgetBuddy/            # Main app target
│   ├── App/                # Entry point, root coordinator, bootstrap wiring
│   ├── AppIntents/         # App Intents, app entities, shortcuts provider, intent helpers
│   ├── Features/           # One folder per product area (planned: extract to packages)
│   │   ├── Dashboard/
│   │   ├── Transactions/
│   │   ├── Categories/
│   │   ├── Charts/
│   │   └── Settings/
│   ├── Infrastructure/     # All network, auth, config, persistence concerns
│   │   ├── API/            # AuthenticatedContractsClient, AppError
│   │   ├── Auth/           # OIDCAuthCoordinator, TokenStore, OIDCModels
│   │   ├── Config/         # AppRuntimeConfig, ConfigService, RuntimeEnvironmentStore
│   │   ├── Connectivity/   # ConnectivityMonitor (NWPathMonitor)
│   │   ├── Preferences/    # PreferencesStore (UserDefaults-backed)
│   │   ├── Repositories/   # TransactionsRepository, CategoriesRepository, DashboardRepository
│   │   └── Logging/        # OSLog category extensions
│   ├── SharedUI/           # App target's own UI components
│   ├── Shared/             # App target's own shared code
│   └── Mocks/              # MockData + MockRepositories for previews/tests
├── BudgetBuddyTests/
├── BudgetBuddyUITests/
├── WidgetExtension/        # WidgetKit extension — home-screen widgets + Control Center control
│                           # depends only on BudgetBuddyShared (no auth, no contracts)
├── Config/                 # Build configuration / xcconfig files
├── Docs/                   # Architecture and planning documents (read these first)
│   ├── 01-overview.md
│   ├── 02-swiftui-architecture.md
│   ├── 03-migration-plan.md
│   ├── 04-screen-mapping.md
│   ├── 05-tasks-backlog.md
│   └── 06-packages.md      # Package structure and modularization strategy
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
| Charts | `ChartsFeatureModel` | `ChartsRootView` |
| Settings | — | `SettingsRootView` |

### Navigation Model

**iPhone**: `TabView` with primary tabs: Dashboard / Transactions / Categories. Charts opens from a button on the Dashboard screen (not a tab). Settings is a modal sheet triggered from a profile toolbar button (`person.crop.circle`), accessible from any screen. A contextual `Tab(role: .search)` pill appears when on the Transactions or Search section, opening a dedicated `TransactionSearchView` with its own `TransactionsFeatureModel` instance.

**iPad / macOS**: `NavigationSplitView` with sidebar containing Dashboard / Transactions / Categories / Charts. Settings is a modal sheet triggered from the profile toolbar button, available from any screen.

---

## Swift Packages

### BudgetBuddyShared
- **Purpose**: Shared domain logic used by both main app and `WidgetExtension`
- **Contents**: `AppIntentHandoff`, `AppLaunchPayloads`, `DeepLink`, `TimeRange`, `WidgetSnapshot`, `WidgetSnapshotStore`, `TransactionAmountFormatter`
- **Dependencies**: None (intentionally minimal)
- **Why**: `WidgetExtension` cannot link the main app, auth services, or contracts. All widget data passes through `WidgetSnapshotStore` (App Group JSON), and shared app-launch payloads keep deep-link transport contract-independent.

### BudgetBuddySharedUI
- **Purpose**: Reusable SwiftUI components, design tokens, and contract-driven validation
- **Contents**: View modifiers, typography, components, input validation, currency formatting
- **Dependencies**: `BudgetBuddyShared`, `BudgetBuddyContracts`
- **Components**:
  - **`TimeRange` & `TimeRangeMenu`** — date range selection; shared by Dashboard and Charts
  - **`CurrencyResolver`** — determines dominant currency from transactions
  - **`SchemaValidation`** — contract-driven validation (never hardcoded); rules from `TransactionWrite`, `CategoryWrite`, etc.
  - **`SettingsProfileToolbar`** — consistent settings access across screens
  - **`ScheduledBadge`** — visual indicator for scheduled items
  - **`Font+Rows`** — row typography system
  - **`View+AppListStyle`, `View+GlassEffect`** — reusable view modifiers
  - **`destructiveConfirmation`** — standard native alert for delete/irreversible confirmations; used by all delete flows so confirmations stay consistent
  - **`AmountStyle`, `GlassGroup`, `FeaturePlaceholderView`** — design system components

---

## Xcode Target Membership

`AGENTS.md`, `README.md`, the `Docs/` folder, and the `.claude/` folder are developer documentation. They must not be added to the Xcode app target — doing so would embed them in the app bundle and archive builds.

The project uses Xcode 16 filesystem-synchronized groups. Any `*.md` file inside a synced group folder (e.g. `BudgetBuddy/BudgetBuddy/`) is already excluded via `membershipExceptions` in the project file. Top-level files and folders outside the synced boundary (`AGENTS.md`, `README.md`, `Docs/`, `.claude/`) are intentionally not referenced in the project at all and should remain so.

---

## Current Implementation Status (as of 2026-06-06)

Phases 0–4 are complete. Phase 5 (Settings, Resilience, and Polish) is in progress.

Open tasks (from `Docs/05-tasks-backlog.md`):
- [ ] Verify authenticated calls to categories/transactions succeed end-to-end
- [ ] Dashboard summary endpoint integration (blocked on backend)
- [ ] Dashboard accuracy verification and performance review
- [ ] Profile-link behavior from Settings (blocked on identity provider support)
- [ ] Standardize success/error feedback patterns across features
- [ ] Accessibility review of primary flows
- [ ] Keep native implementation aligned with contracts as the backend evolves
- [ ] Keep SharedUI component documentation in AGENTS.md synchronized as new components are added

---

## Future Modularization Plan (Phase 5.1+)

### Feature Packages (Planned)

**Objective:** Extract each feature (Dashboard, Transactions, Categories, Charts, Settings) into a separate Swift package for:
- Clear module boundaries and ownership
- Independent feature testing with injected mocks
- Easier code review (feature changes isolated to feature packages)
- Potential reuse in other Budget Buddy clients or platforms

**Target extractions:**
- `BudgetBuddyDashboard` — dashboard screen, summary aggregation, drill-down navigation
- `BudgetBuddyTransactions` — list, filters, add/edit/delete, search
- `BudgetBuddyCategories` — list, add/edit/delete, category picker
- `BudgetBuddyCharts` — all chart types (category breakdown, income vs. expense, daily spending, net balance trend)
- `BudgetBuddySettings` — preference UI and sign-out

**Extraction constraints:**
- Feature packages depend on `BudgetBuddySharedUI`, `BudgetBuddyContracts`, and contract-generated repositories
- Feature packages should NOT directly use `Container.shared` (FactoryKit) — accept injected dependencies or define local factories
- Repositories remain in shared Infrastructure (unless they become feature-specific)
- Extraction happens incrementally (one feature at a time, not all at once)

**What stays in main app:**
- `Infrastructure/` — shared Auth, API, Config, Connectivity, Repositories
- `App/` — bootstrap and root coordinator
- `Mocks/` — shared test data and mock repositories

See [`Docs/06-packages.md`](Docs/06-packages.md) for detailed package strategy and roadmap.

---

## Key Invariants — Do Not Break

1. **Minor units**: transaction amounts are always stored and sent as integers (cents, pence, etc.). Display helpers must divide; write helpers must multiply.
2. **No direct API calls from views** — all server access goes through repositories.
3. **FactoryKit for DI** — do not introduce a second service-locator or pass dependencies through the environment unless the existing FactoryKit pattern genuinely cannot support the use case.
4. **Dashboard aggregation cap** — `DashboardRepository` fetches at most 10 pages × 200 transactions. This is an intentional safety limit.
5. **Token refresh deduplication** — `OIDCAuthCoordinator` coalesces concurrent refresh calls into one `Task`. Do not bypass this with a second refresh path.
6. **Auth actor isolation** — `OIDCAuthCoordinator` is an `actor`; never store a mutable copy of its internal state outside the actor.
7. **Schema-driven validation** — User input must be validated against contract-generated rules via `SchemaValidation`. Never hardcode limits; they come from the contracts package.
8. **Widget extension isolation** — `WidgetExtension` must not link `BudgetBuddyContracts`, access `Container.shared` (FactoryKit), or touch Keychain / auth. All data passes through `WidgetSnapshotStore` (App Group JSON). Amounts are `Int64` minor units; format via `TransactionAmountFormatter` only at display time.
9. **No package circular dependencies** — packages must form a DAG (directed acyclic graph); no package can depend on a package that depends on it.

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
| `[Charts]` | `Features/Charts/` |
| `[Settings]` | `Features/Settings/` |
| `[Auth]` | `Infrastructure/Auth/` |
| `[API]` | `Infrastructure/API/` |
| `[Core]` | Infrastructure, DI, bootstrap, repositories |
| `[UI]` | `SharedUI/`, design tokens, reusable components |
| `[Widgets]` | `WidgetExtension/` |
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
| `Docs/06-packages.md` | Current package structure and future modularization strategy |
