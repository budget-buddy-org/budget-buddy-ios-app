# Features/Dashboard

Financial summary screen for a selectable time range.

## Files

| File | Purpose |
|------|---------|
| `DashboardFeatureModel.swift` | Owns `selectedRange`, `summary`, and `viewState`; calls `DashboardRepository.fetchSummary(in:)` |
| `DashboardRootView.swift` | Root view; `TimeRangeMenu` toolbar, content switch on `viewState`, `SummaryTotalsRow`, `CategoryBreakdownRow`, `RecentTransactionRow` subviews. On a compact iPhone it also exposes a toolbar button that presents Charts as a sheet. |

## Data flow

There is no dedicated summary API endpoint. `DashboardRepository` fetches the complete set of transactions for the selected range (via `TransactionsRepository.allTransactions(start:end:)`, which paginates until the server's reported total is reached) and all categories concurrently via `async let`, then passes the raw data to the `nonisolated` free function `buildSummary` which computes:

- `totalExpense` / `totalIncome` — sum of minor-unit amounts by type
- `breakdowns` — per-category expense + income totals, sorted by expense descending
- `recentTransactions` — the 5 most recent transactions (API returns `.desc` order, so `prefix(5)` is used)
- `currency` — the most frequently occurring currency code in the range

A `nil` interval means "all time" (the `All` range), in which case no date bounds are sent.

## Navigation

Range changes are driven by the shared `TimeRangeMenu` in the toolbar bound to `model.selectedRange` (the same selector Charts uses). `.task(id: model.selectedRange)` cancels and restarts the load automatically on each change.

Tapping a category row calls `coordinator.showTransactions(with:)` pre-filtered to that category and the range's interval. The "See All" button in the Recent Transactions header navigates to all transactions for the range without a category filter.
