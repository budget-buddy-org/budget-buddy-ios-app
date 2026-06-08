# Features/Categories

Paginated category list with full CRUD.

## Files

| File | Purpose |
|------|---------|
| `CategoriesFeatureModel.swift` | Pagination state, editor draft (category name string), optimistic delete, sheet routing |
| `CategoriesRootView.swift` | Root view with infinite scroll, swipe actions, confirmation dialog for delete |
| `CategoryEditorView.swift` | Add / edit form with a single name field |

## Key behaviours

**Editor draft:** The draft is a plain `String` (the category name). No separate struct is needed since categories only have a name field.

**Optimistic delete:** The category is removed from the list immediately. If the DELETE call fails, the snapshot is restored and the failure is surfaced via `viewState = .error(appError)` so the list's inline error banner renders it. (It is **not** written to `editorErrorMessage` — the editor sheet isn't mounted for a list-triggered delete, so that message would be silently discarded; see issue #83.)

**Update strategy:** `CategoriesRepository.update` uses a full PUT (`replaceCategory`) since `Category` only has a `name` field — there is no partial-update endpoint.

**Propagation:** Category changes are visible in the transaction editor's category picker because `TransactionsFeatureModel.loadCategoriesIfNeeded()` re-fetches on each editor open.
