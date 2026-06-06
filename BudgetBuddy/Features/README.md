# Features

Each subdirectory is a self-contained feature module: a `@MainActor @Observable` model class, a root view, and any supporting views (editor, filters, rows).

## Feature modules

| Directory | Description | Status |
|-----------|-------------|--------|
| [`Dashboard/`](Dashboard/README.md) | Monthly financial summary with category breakdown and recent transactions | In app target |
| [`Transactions/`](Transactions/README.md) | Paginated transaction list with add/edit/delete and filter support | In app target |
| [`Categories/`](Categories/README.md) | Paginated category list with add/edit/delete | In app target |
| [`Charts/`](Charts/) | Category breakdown, income vs. expense, daily spending, net balance trend | In app target |
| [`Settings/`](Settings/) | Theme picker, connectivity status, version info, sign-out | In app target |

## Common pattern

Every feature follows the same structure:

```
FooFeatureModel   @MainActor @Observable
  ViewState       idle | loading | loaded | empty | error(AppError)
  EditorMode      create | edit(id)         (if the feature has a form)
  Sheet           editor(EditorMode) | ...  (if the feature uses sheets)

FooRootView       @ViewBuilder switch on model.viewState
  .task           loads data on appear; restarts on key change
  .refreshable    pull-to-refresh
  .sheet(item:)   presents editor sheet

FooEditorView     form bound to model draft state
```

The model resolves its repository from `Container.shared` by default and accepts an injected override via `init(repository:)` for previews and tests.

## Dependencies

- **Shared infrastructure**: All features depend on `Infrastructure/` for repositories, auth, API client, and error handling
- **Reusable UI**: All features use components from `BudgetBuddySharedUI` package (TimeRange, CurrencyResolver, SchemaValidation, etc.)
- **Contracts**: All features use models and validation rules from `BudgetBuddyContracts` (generated Swift package)

## Future: Feature Packages (Phase 5.1+)

Each feature is planned to be extracted into its own Swift package:

- `BudgetBuddyDashboard` — extracted from `Features/Dashboard/`
- `BudgetBuddyTransactions` — extracted from `Features/Transactions/`
- `BudgetBuddyCategories` — extracted from `Features/Categories/`
- `BudgetBuddyCharts` — extracted from `Features/Charts/`
- `BudgetBuddySettings` — extracted from `Features/Settings/`

**Benefits:**
- Clear module boundaries and ownership
- Independent feature testing with injected mock repositories
- Easier code review (feature changes isolated to feature packages)
- Potential reuse in other Budget Buddy clients

**Constraints:**
- Feature packages should accept injected dependencies rather than directly accessing `Container.shared` (FactoryKit)
- Repositories remain in shared `Infrastructure/` layer (unless they become feature-specific)
- Extraction happens incrementally, one feature at a time

See [`Docs/06-packages.md`](../../../Docs/06-packages.md) for detailed strategy.
