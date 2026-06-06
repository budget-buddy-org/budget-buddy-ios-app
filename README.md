# BudgetBuddy — Native App

A SwiftUI multiplatform app (iOS, iPadOS, macOS) for the Budget Buddy personal finance product. It talks to the Budget Buddy REST API via generated Swift contracts and uses OIDC for authentication.

---

## Project layout

```
BudgetBuddy/
├── Packages/                 # Swift Package Manager modules
│   ├── BudgetBuddyShared/    # Shared domain logic for main app and widgets
│   │   ├── DeepLink, TimeRange, WidgetSnapshot, TransactionAmountFormatter
│   │   └── minimal dependencies (no auth, no contracts)
│   └── BudgetBuddySharedUI/  # Design system, reusable views, contract-driven validation
│       ├── TimeRange UI, CurrencyResolver, SchemaValidation, Font+Rows, GlassGroup
│       └── depends on: BudgetBuddyShared, BudgetBuddyContracts
├── BudgetBuddy/              # Main app target
│   ├── App/                  # Entry point, coordinator, DI container, shell views
│   ├── Features/             # Screen-level feature modules (planned: extract to packages)
│   │   ├── Dashboard/        # Monthly summary, category breakdown, recent transactions
│   │   ├── Transactions/     # Paginated list, add/edit/delete, filters
│   │   ├── Categories/       # Paginated list, add/edit/delete
│   │   ├── Charts/           # Category breakdown, income vs expense, net balance trend, daily spending
│   │   └── Settings/         # Theme, connectivity status, version, sign-out
│   ├── Infrastructure/       # Cross-cutting services and repositories
│   │   ├── API/              # Authenticated client, AppError, ErrorMapper
│   │   ├── Auth/             # OIDC flow, token store, session management
│   │   ├── Config/           # Runtime configuration (API URL, OIDC settings)
│   │   ├── Connectivity/     # NWPathMonitor-based offline detection
│   │   ├── Preferences/      # UserDefaults-backed user preferences
│   │   └── Repositories/     # Data access layer over generated contracts
│   ├── SharedUI/             # App-specific UI components
│   ├── Shared/               # App-specific shared code
│   └── Mocks/                # MockData and MockRepositories for previews and tests
├── WidgetExtension/          # Home screen widgets and Control Center control
│   └── depends on: BudgetBuddyShared only (no auth, no contracts)
├── BudgetBuddyTests/         # Unit tests
├── BudgetBuddyUITests/       # UI tests
├── Config/                   # Build configuration (xcconfig files)
├── Docs/                     # Architecture and reference documents
├── AGENTS.md                 # Agent and AI assistant guide
└── README.md                 # This file
```

---

## Architecture

**Navigation model:** `RootCoordinator` (a `@MainActor @Observable` class) owns session state, bootstrap phase, tab selection, and cross-feature navigation (e.g. dashboard drill-down into transactions). It is injected into the view hierarchy via `@Environment`.

**iPhone navigation:** `TabView` with three primary tabs (Dashboard / Transactions / Categories). Charts opens from a button on the Dashboard screen. Settings is a modal sheet triggered from a profile toolbar button (`person.crop.circle`). Search appears as a contextual `Tab(role: .search)` pill when on the Transactions or Search section.

**iPad/macOS navigation:** `NavigationSplitView` with a sidebar containing Dashboard / Transactions / Categories / Charts. Settings is a modal sheet triggered from the profile toolbar button, available from any screen.

**Dependency injection:** [FactoryKit](https://github.com/hmlongco/Factory) — all shared services and repositories are registered as singletons in `AppContainer.swift` (`Container` extension). Feature models resolve dependencies from `Container.shared` by default and accept injected overrides for testing.

**Feature model pattern:** Each feature has a `@MainActor @Observable` model class that owns `ViewState` (idle / loading / loaded / empty / error), drives a `@ViewBuilder` content switch in the root view, and holds sheet/editor state. Views are thin: they observe the model and forward user actions to it.

**Error handling:** Repositories throw `AppError` (mapped from generated `ErrorResponse` by `ErrorMapper`). Feature models store `ViewState.error(AppError)` so views can distinguish transport failures (server unreachable → "Service Unavailable" UI) from structured API errors.

**Concurrency:** `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`. Feature models run on the main actor. Computation-heavy aggregation (e.g. dashboard `buildSummary`) uses `nonisolated` free functions. Connectivity callbacks hop back to `@MainActor` via `Task { @MainActor in ... }`.

**Theme:** `ColorSchemePreference` is persisted to UserDefaults via `PreferencesStore`. `RootView` observes it through `@AppStorage` and applies `.preferredColorScheme(_:)` so changes propagate app-wide without requiring a restart.

**Schema-driven validation:** User input is validated against contract-generated rules through `SchemaValidation`. Amount bounds come from `TransactionWrite.amountRule`, category names from `CategoryWrite.nameRule`, etc. — never hardcoded limits.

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

Architecture and reference documents live in [`Docs/`](Docs/):

| File | Contents |
|------|----------|
| `01-overview.md` | Product behavior reference, API constraints, native parity guidance |
| `02-swiftui-architecture.md` | Implemented SwiftUI architecture and layer responsibilities |
| `03-migration-plan.md` | Phased build plan (phases 0–4 complete, phase 5 in progress) |
| `04-screen-mapping.md` | Web-to-native screen and flow mapping |
| `05-tasks-backlog.md` | Execution checklist with current completion status |
| `06-packages.md` | Swift Package structure, current packages, and future modularization strategy |

---

## Xcode target membership

`README.md`, `AGENTS.md`, the `Docs/` folder, and the `.claude/` folder are developer documentation — they must not be added to the Xcode app target. Including them would embed the files in the app bundle and cause them to appear in archive builds.

The project uses Xcode 16's filesystem-synchronized groups. Any `*.md` file that ends up inside a synced group folder (e.g. within `BudgetBuddy/BudgetBuddy/`) is automatically excluded from the build target via `membershipExceptions` in the project file. Top-level files and folders outside the synced group boundary (`README.md`, `AGENTS.md`, `Docs/`, `.claude/`) are not added to the project at all and should stay that way.
