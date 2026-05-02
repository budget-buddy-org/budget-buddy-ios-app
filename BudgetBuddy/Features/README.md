# Features

Each subdirectory is a self-contained feature module: a `@MainActor @Observable` model class, a root view, and any supporting views (editor, filters, rows).

## Feature modules

| Directory | Description |
|-----------|-------------|
| [`Dashboard/`](Dashboard/README.md) | Monthly financial summary with category breakdown and recent transactions |
| [`Transactions/`](Transactions/README.md) | Paginated transaction list with add/edit/delete and filter support |
| [`Categories/`](Categories/README.md) | Paginated category list with add/edit/delete |
| [`Settings/`](Settings/) | Theme picker, connectivity status, version info, sign-out |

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
