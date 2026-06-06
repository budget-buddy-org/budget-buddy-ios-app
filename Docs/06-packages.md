# Swift Package Structure And Modularization

## Current Package Organization

The BudgetBuddy project uses Swift Package Manager (SPM) to organize code into logical, reusable modules. This enables better dependency management, cleaner separation of concerns, and facilitates future extraction of feature packages for use in other projects (widgets, extensions, shared libraries).

### Active Packages

#### `BudgetBuddyShared`

**Location:** `Packages/BudgetBuddyShared/`

**Purpose:** Shared domain logic, models, and utilities that are used by both the main app and extensions (widgets, WidgetExtension).

**Contents:**

- `DeepLink` — deep-link routing model for cross-feature navigation
- `TimeRange` — time-range enumeration and calculation logic (shared with `BudgetBuddySharedUI`)
- `WidgetSnapshot` — lightweight transaction and category models for widget display
- `WidgetSnapshotStore` — App Group JSON persistence layer for widget data
- `TransactionAmountFormatter` — minor-unit conversion and currency formatting

**Dependencies:**

- None (intentionally minimal to keep lightweight)

**Platforms:**

- iOS 17.5+
- macOS 14.5+

**Why it exists:**

- `WidgetExtension` must not link `BudgetBuddyContracts`, access `Container.shared` (FactoryKit), or touch Keychain
- All widget data passes through `WidgetSnapshotStore` (App Group JSON)
- Shared types allow widget and main app to use consistent domain models for serialization

---

#### `BudgetBuddySharedUI`

**Location:** `Packages/BudgetBuddySharedUI/`

**Purpose:** Reusable SwiftUI components, design tokens, and patterns used across features.

**Contents:**

- View modifiers and extensions (`View+AppListStyle`, `View+GlassEffect`)
- Typography helpers (`Font+Rows`)
- Design components (`GlassGroup`, `FeaturePlaceholderView`)
- Input validation (`SchemaValidation`) — contract-driven validation rules
- Time range selection UI (`TimeRange`, `TimeRangeMenu`)
- Currency and amount formatting (`CurrencyResolver`, `AmountStyle`)
- UI badges and indicators (`ScheduledBadge`)

**Dependencies:**

- `BudgetBuddyContracts` — from `budget-buddy-contracts` package
- `BudgetBuddyShared` — for shared domain logic

**Platforms:**

- iOS 17.5+
- macOS 14.5+

**Why it exists:**

- Components are reusable across all features (Dashboard, Transactions, Categories, Charts)
- Validation is contract-driven, not duplicated in each feature
- Clear separation of view layer from business logic
- Facilitates design system evolution without touching feature code

---

### Main App Target

**Location:** `BudgetBuddy/BudgetBuddy/`

**Structure:**

```
BudgetBuddy/
├── App/                         # Entry point and bootstrap
├── Features/                    # Feature modules (in-app, not yet packages)
│   ├── Dashboard/
│   ├── Transactions/
│   ├── Categories/
│   ├── Charts/
│   └── Settings/
├── Infrastructure/              # Core services and repositories
├── Mocks/                       # Mock data and repositories
├── Shared/                      # App-specific shared code
└── SharedUI/                    # App target's own UI components
```

**Key characteristic:** Features are currently organized as folders in the main app target, not separate packages.

---

## Dependency Graph

```
WidgetExtension
    ↓
BudgetBuddyShared
    ↓
BudgetBuddyApp (main target)
    ├─ Features (Dashboard, Transactions, Categories, Charts, Settings)
    ├─ Infrastructure (Auth, API, Repositories, Config)
    ├─ BudgetBuddySharedUI ←─┐
    │   ├─ BudgetBuddyShared  │
    │   └─ BudgetBuddyContracts (external)
    └─ Mocks
```

**Key invariant:** Packages do not have circular dependencies. The main app and its features depend on packages, not the reverse.

---

## Why Current Packages Exist

### `BudgetBuddyShared` — Widget Isolation

Widgets are platform extensions with strict runtime constraints:

1. **No app dependencies** — cannot link the main app or FactoryKit
2. **No auth** — cannot access Keychain or OIDC tokens
3. **Limited persistence** — can only use App Group shared container
4. **Lightweight data** — must serialize/deserialize via JSON

`BudgetBuddyShared` is intentionally minimal (5 types) so that widgets can include it without pulling in the entire dependency tree. All widget data passes through `WidgetSnapshotStore`, a JSON file in the shared App Group container.

### `BudgetBuddySharedUI` — Design System And Validation

SwiftUI components and validation rules are often duplicated across teams. `BudgetBuddySharedUI` centralizes:

- Contract-driven validation (never hardcoded)
- Design tokens and typography
- Reusable view components
- Currency and time formatting

This ensures all features use the same validation rules derived from the API contracts, and reduces maintenance burden if design system changes are needed.

---

## Future Modularization Plan

### Phase 5.1: Feature Packages (Planned)

**Objective:** Extract each feature (Dashboard, Transactions, Categories, Charts) into a separate SPM package for better code organization, easier testing, and potential reuse.

**Rationale:**

1. **Clear boundaries** — each feature package owns its state, views, and feature-specific repositories
2. **Independent testing** — feature packages can be tested in isolation with mock infrastructure
3. **Easier code review** — feature changes are isolated to feature packages, reducing diff noise
4. **Future sharing** — if Budget Buddy Android or other clients are built, feature-specific UI and logic can be shared
5. **Incremental adoption** — one feature can be extracted at a time

**Target packages:**

- `BudgetBuddyDashboard` — dashboard screen, summary aggregation, drill-down navigation
- `BudgetBuddyTransactions` — list, filters, add/edit/delete, search
- `BudgetBuddyCategories` — list, add/edit/delete, picker for transaction forms
- `BudgetBuddyCharts` — all chart types (category breakdown, income vs. expense, daily spending, net balance trend)
- `BudgetBuddySettings` — preference UI and sign-out

**Not extracted (shared infrastructure):**

- `Infrastructure/` — Auth, API, Config, Connectivity, Repositories (shared by all features)
- `Mocks/` — Mock data and test repositories
- `App/` — Bootstrap and root coordinator

**Why not extract everything:**

- Infrastructure services are used by all features and the main app
- Extracting infrastructure packages would create too many cross-package dependencies
- The cost of package management overhead would outweigh the benefit for internal-only infrastructure

**Extraction process (per feature):**

1. Create `Packages/BudgetBuddy<Feature>/Package.swift` with dependencies on `BudgetBuddySharedUI`, `BudgetBuddyContracts`, and contracts-generated repositories
2. Move feature folder from `Features/` to `Packages/BudgetBuddy<Feature>/Sources/`
3. Update imports to reference package public APIs instead of relative imports
4. Add feature package as a dependency to the main app's `project.pbxproj` or equivalent
5. Keep feature repositories in main app Infrastructure for now (later: move to feature packages if they become feature-specific)

**Constraints:**

- Feature packages must NOT directly import `Container.shared` (FactoryKit) — instead, they should accept injected dependencies or define their own local factories
- Feature packages should own their feature models and views, but repositories may remain in the shared Infrastructure layer
- Test targets for each feature package should use mock implementations injected at boundaries

**Timeline:** Exploratory — to be prioritized after Phase 5 (Settings) completes.

### Phase 5.2: Infrastructure Packages (Deferred)

If feature packages prove valuable, consider extracting:

- `BudgetBuddyAuth` — OIDC flow and token management
- `BudgetBuddyAPI` — authenticated HTTP client and error mapping
- `BudgetBuddyRepositories` — data access layer (may become part of feature packages instead)

**Rationale:** Shared infrastructure could be reused in other Budget Buddy clients (mobile extensions, admin tools, etc.).

**Risk:** Over-modularization. Infrastructure extraction should only happen if there's a concrete need (e.g., building a second client that would share auth and API code).

---

## Adding New Packages

When a new package is needed:

1. **Create structure:**
   ```bash
   mkdir -p Packages/BudgetBuddy<Name>
   mkdir -p Packages/BudgetBuddy<Name>/Sources/BudgetBuddy<Name>
   mkdir -p Packages/BudgetBuddy<Name>/Tests
   ```

2. **Create `Package.swift`:**
   - Match Swift tools version (6.2)
   - Set platforms to iOS 17.5+, macOS 14.5+
   - Declare dependencies on other packages (not the main app)
   - Public library product

3. **Add to Xcode project:**
   - File → Add Packages → Local
   - Or update the main app's package dependencies if building via Xcode

4. **Update this document** — add the new package to the "Current Package Organization" section.

**Naming convention:** `BudgetBuddy<Purpose>` (e.g., `BudgetBuddyAnalytics`, `BudgetBuddyReporting`)

---

## Key Invariants — Do Not Break

1. **Packages have no circular dependencies** — a package can depend on another, but not vice versa
2. **Widget isolation** — `WidgetExtension` must only depend on `BudgetBuddyShared`; it cannot link infrastructure or contracts
3. **Contract-driven validation** — validation rules always come from `SchemaValidation` and contracts, never hardcoded
4. **Public APIs** — if a package is used by the main app or other packages, its public types must be intentional (not internal or private)
5. **No duplicate types** — if a type needs to be shared, move it to the appropriate package rather than duplicating

---

## Testing Packages

Each package can have its own test target:

```swift
.testTarget(
    name: "BudgetBuddy<Name>Tests",
    dependencies: ["BudgetBuddy<Name>"]
)
```

For feature packages extracted in the future:

- Use mock implementations of repositories and services (injected at the feature boundary)
- Keep integration tests in `BudgetBuddyTests/` if they test cross-feature interactions
- Unit tests for package-specific logic go in the package's test target

---

## References

- [Swift Package Manager Documentation](https://swift.org/package-manager/)
- [AGENTS.md](AGENTS.md) — current implementation status
- [02-swiftui-architecture.md](02-swiftui-architecture.md) — dependency injection strategy
