# Target SwiftUI Architecture

## Goal

Build a SwiftUI native client for iPhone, iPad, and macOS that matches the current Budget Buddy product behavior while using native patterns for authentication, navigation, state ownership, and persistence.

This document describes the target architecture. It does not describe the current implementation in `BudgetBuddy`, which is still only an early native foundation.

## Architectural Principles

- treat the web app as the behavioral reference, not as an implementation template
- treat `budget-buddy-contracts` as the API source of truth
- centralize auth, networking, and error mapping early
- keep server state separate from app state and preferences
- prefer generated Swift contract models and client surfaces over hand-maintained transport types
- use `FactoryKit` as the primary dependency registration and resolution mechanism

## Proposed Layers

### 1. App Bootstrap Layer

Responsibilities:

- start the app from the current native shell
- load runtime configuration
- initialize auth services
- initialize the shared API client
- trigger Factory-backed service and repository composition
- select the correct root scene based on bootstrap and auth state

Suggested responsibilities and types:

- `BudgetBuddyApp`
- `AppBootstrapper`
- `RootCoordinator` or equivalent root navigation owner

Dependency composition direction:

- use `FactoryKit` containers or container extensions as the source of truth for shared services
- keep `AppBootstrapper` focused on startup sequencing, not as a long-lived dependency container
- treat `AppDependencies` as optional bootstrap or runtime metadata only if it remains useful; it should not become the central service graph
- resolve dependencies at the app, coordinator, or feature boundary rather than constructing infrastructure services directly inside views

Recommended bootstrap order:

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

Suggested services:

- `ConfigService`
- `AuthCoordinator`
- `TokenStore`
- `APIClient`
- `ErrorLogger`
- `PreferencesStore`

Architecture notes:

- translate the web OIDC flow into native auth APIs instead of copying redirect-route mechanics
- store tokens in Keychain rather than user defaults
- centralize bearer-token attachment in one network path
- centralize 401 handling and re-authentication decisions
- decode RFC 9457 problem details into shared error types
- register infrastructure services in Factory so app and feature entry points resolve the same shared instances consistently

Planned Factory registration areas for Phase 1:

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

Preferred direction:

- use the committed Swift package in `budget-buddy-contracts/Sources/BudgetBuddyContracts/`
- avoid duplicating request and response models unless native-only mapping becomes necessary

Suggested repositories:

- `TransactionsRepository`
- `CategoriesRepository`
- `DashboardRepository`

Repository notes:

- `TransactionsRepository` should own paginated fetches, filtered queries, detail fetches for edit flows, create/update/delete, and list invalidation rules
- `CategoriesRepository` should own paginated fetches, create/update/delete, and optimistic delete or undo support if kept
- `DashboardRepository` should either call a future summary endpoint or temporarily coordinate bounded client-side aggregation over paginated transactions
- repositories should be registered and resolved through Factory rather than wired through a custom global dependency container

### 4. Presentation Layer

Responsibilities:

- screen state
- loading, empty, error, and offline states
- view-specific actions and navigation triggers
- mutation feedback and retry behavior

Suggested screen owners:

- dashboard screen state owner
- transactions list state owner
- transaction editor state owner
- categories screen state owner
- settings screen state owner

The exact type names do not need to mirror the web app. The important constraint is that views should not call the raw API client directly.
Views should also avoid manual construction of shared infrastructure services; resolve only the minimal feature dependencies at the appropriate boundary.

## Navigation Model

### iPhone

Use `TabView` for the primary sections:

- Dashboard
- Transactions
- Categories
- Settings

Use sheets or full-screen covers for:

- add/edit transaction
- filters
- add/edit category where appropriate

### iPad And macOS

Use `NavigationSplitView` or a comparable native split layout:

- sidebar for top-level sections
- detail area for active content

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

This state should live in repositories and screen-level state owners, not in a single global mutable store.

### Preferences State

Examples:

- theme mode
- native-only appearance options that survive design review
- onboarding or local presentation preferences

This should live in a dedicated preferences store rather than being mixed into networked data flows.

## Dashboard Strategy

The current contracts do not define a dashboard summary endpoint.

Preferred order:

1. add a compact summary endpoint to the backend and contracts
2. use `DashboardRepository` to fetch aggregated data directly
3. if unavailable, implement a temporary fallback that aggregates paginated transactions client-side with explicit fetch caps and careful performance monitoring

The native architecture should not assume an unlimited client-side scan of all transactions.

## Error Handling

The architecture should preserve the web app's discipline around visible state:

- skeletons during loading
- explicit empty states
- screen-level retry paths
- offline and API-unavailable messaging
- non-blocking success and failure feedback

Not every web UI mechanism needs a native equivalent, but the underlying product behavior should remain.

## Current-State Reminder

At the time of writing:

- `BudgetBuddy` has an early root flow and multiplatform shell, but no real product services yet
- no repositories, auth coordinator, or API integration exist yet
- `FactoryKit` is linked in the project and is the intended DI mechanism for the next implementation stages
- these layers are implementation targets, not a description of code already present in the app
