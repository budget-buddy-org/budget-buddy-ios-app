# Features/Transactions

Paginated transaction list with full CRUD and filter support.

## Files

| File | Purpose |
|------|---------|
| `TransactionsFeatureModel.swift` | Pagination state, filter state, editor draft, optimistic delete, sheet routing |
| `TransactionsRootView.swift` | Root view with infinite scroll, swipe actions, context menus, filter badge |
| `TransactionDayList.swift` | Date-grouped list with per-day net totals, shared by the Transactions screen and search |
| `TransactionEditorView.swift` | Add / edit form: category picker, amount, type, currency, date, description |
| `TransactionFiltersView.swift` | Filter sheet: category, date range, transaction type, sort order |
| `TransactionAmountFormatter.swift` | Converts between minor-unit `Int64` and user-facing decimal strings |

## Key behaviours

**Pagination:** `TransactionsRepository.list` is called with `page: 0` on first load. `loadMoreIfNeeded(currentItem:)` triggers the next page when the last visible row matches the last item in the list.

**Filters:** `activeFilters` drives every `list` query. `draftFilters` are mutated in `TransactionFiltersView` and committed by `applyFilters()`. Filter state is also set externally by `RootCoordinator` (dashboard drill-down) via `consumePendingTransactionsFilters()`.

**Optimistic delete:** The transaction is removed from the list immediately. If the DELETE call fails, the snapshot is restored and the failure is surfaced via `viewState = .error(appError)`, which renders the list's inline error banner. (It is **not** written to `editorErrorMessage` — the editor sheet isn't mounted for a list-triggered delete, so that message would be silently discarded; see issue #83.)

**Date grouping:** `rebuildGroupedTransactions()` buckets transactions into per-day `TransactionDay` groups (each with a net total). `TransactionDayList` renders one `List` `Section` per day and **must** pin an explicit `.id(day.id)` on each section — otherwise `List` diffs the `ForEach`-generated sections positionally and leaves a stale (ghost) header behind when a delete removes a day or changes a day's total (issue #73).

**Amount handling:** All amounts are stored and transmitted as minor units (`Int64`). `TransactionAmountFormatter` handles the decimal ↔ minor-unit conversion in the editor.
