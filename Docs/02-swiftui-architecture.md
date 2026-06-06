# Target SwiftUI Architecture

## Goal

Build a SwiftUI native client for iPhone, iPad, and macOS that matches the current Budget Buddy product behavior while using native patterns for authentication, navigation, state ownership, and persistence. This architecture is implemented in the current `BudgetBuddy` app.

## Architectural Principles

- treat the web app as the behavioral reference, not as an implementation template
- treat `budget-buddy-contracts` as the API source of truth
- centralize auth, networking, and error mapping early
- keep server state separate from app state and preferences
- prefer generated Swift contract models and client surfaces over hand-maintained transport types
- use `FactoryKit` as the primary dependency registration and resolution mechanism

## Implemented Layers

### 1. App Bootstrap Layer

Responsibilities:

- start the app from the current native shell
- load runtime configuration
- initialize auth services
- initialize the shared API client
- trigger Factory-backed service and repository composition
- select the correct root scene based on bootstrap and auth state

Key types and responsibilities:

- `BudgetBuddyApp`
- `AppBootstrapper`
- `RootCoordinator` or equivalent root navigation owner

Dependency composition direction:

- use `FactoryKit` containers or container extensions as the source of truth for shared services
- keep `AppBootstrapper` focused on startup sequencing, not as a long-lived dependency container
- treat `AppDependencies` as optional bootstrap or runtime metadata only if it remains useful; it should not become the central service graph
- resolve dependencies at the app, coordinator, or feature boundary rather than constructing infrastructure services directly inside views

Bootstrap order:

1. load config
2. initialize auth coordinator
3. initialize token-aware API client
4. initialize repositories and stores
5. render sign-in flow or authenticated shell

### 2. Infrastructure Layer

Responsibilities:

- runtime configuration
- OIDC login and logout
- token storage
- token refresh
- authenticated HTTP transport
- problem-detail decoding
- error logging
- preferences persistence

Implemented services:

- `ConfigService`
- `AuthCoordinator`
- `TokenStore`
- `APIClient`
- `ErrorLogger`
- `PreferencesStore`

Architecture implementation:

- native OIDC flows instead of redirect-route mechanics
- tokens stored in Keychain rather than user defaults
- centralized bearer-token attachment in network path
- centralized 401 handling and re-authentication decisions
- RFC 9457 problem details decoded into shared error types
- infrastructure services registered in Factory so app and feature entry points resolve the same shared instances consistently

Factory registration areas:

- runtime configuration
- auth coordinator
- token storage and refresh collaborators
- authenticated API client
- error logging and preferences services

### 3. Contracts And Data Access Layer

Responsibilities:

- use generated Swift contract models and operations where practical
- provide a native-facing repository interface over the raw transport layer
- own pagination, caching, invalidation, and optimistic updates
- shield views from transport-level concerns

Current direction:

- use the committed Swift package in `budget-buddy-contracts/Sources/BudgetBuddyContracts/`
- avoid duplicating request and response models unless native-only mapping becomes necessary

Implemented repositories:

- `TransactionsRepository`
- `CategoriesRepository`
- `DashboardRepository`

Repository implementation:

- `TransactionsRepository` owns paginated fetches, filtered queries, detail fetches for edit flows, create/update/delete, and list invalidation rules
- `CategoriesRepository` owns paginated fetches, create/update/delete, and optimistic delete or undo support
- `DashboardRepository` coordinates client-side aggregation over paginated transactions or calls a future summary endpoint
- repositories are registered and resolved through Factory rather than wired through a custom global dependency container

### 4. Presentation Layer

Responsibilities:

- screen state
- loading, empty, error, and offline states
- view-specific actions and navigation triggers
- mutation feedback and retry behavior

Screen state owners:

- dashboard screen state owner
- transactions list state owner
- transaction editor state owner
- categories screen state owner
- charts screen state owner
- settings screen state owner

Implementation notes:

- views do not call the raw API client directly
- views resolve only minimal feature dependencies at the appropriate boundary

## Navigation Model

### iPhone

Use `TabView` for the primary sections:

- Dashboard
- Transactions
- Categories

Charts opens from a button on the Dashboard screen and is not a tab. Settings is a modal sheet triggered from a profile toolbar button (`person.crop.circle`), not a tab. A contextual `Tab(role: .search)` pill appears when on the Transactions or Search section, opening a dedicated transaction search surface (`TransactionSearchView`) with its own fresh `TransactionsFeatureModel` instance.

### iPad And macOS

Use `NavigationSplitView` with sidebar sections:

- Dashboard
- Transactions
- Categories
- Charts

Settings is a modal sheet triggered from a profile toolbar button (`person.crop.circle`), available from any screen.

Use platform-appropriate presentation for editing and filtering:

- sheets
- inspectors
- secondary columns

## State Ownership

Split state into three categories.

### App State

Examples:

- bootstrap phase
- authentication status
- signed-in user session
- connectivity and API availability state

### Server State

Examples:

- paginated transactions
- paginated categories
- transaction detail for edit
- dashboard aggregation inputs or summary response

This state lives in repositories and screen-level state owners, not in a single global mutable store.

### Preferences State

Examples:

- theme mode
- native-only appearance options that survive design review
- onboarding or local presentation preferences

This lives in a dedicated preferences store rather than being mixed into networked data flows.

## Input Validation

User input is validated against contract-generated rules through `SchemaValidation`. This ensures that validation logic is derived from the API contract and never hardcoded:

- Transaction amounts are bounded by `TransactionWrite.amountRule`
- Category names are validated by `CategoryWrite.nameRule`
- Other inputs follow the same contract-driven pattern

This approach eliminates duplication between client and server validation rules.

## Dashboard Strategy

The current contracts do not define a dashboard summary endpoint.

Current implementation approach:

1. client-side aggregation of paginated transactions with explicit fetch caps
2. careful performance monitoring
3. readiness for future dashboard summary endpoint when available

The native architecture does not assume an unlimited client-side scan of all transactions.

## Error Handling

The architecture preserves the web app's discipline around visible state:

- skeletons during loading
- explicit empty states
- screen-level retry paths
- offline and API-unavailable messaging
- non-blocking success and failure feedback

Not every web UI mechanism needs a native equivalent, but the underlying product behavior remains.
