# Features/Dashboard

Monthly financial summary screen.

## Files

| File | Purpose |
|------|---------|
| `DashboardFeatureModel.swift` | Owns `selectedMonth`, `summary`, and `viewState`; calls `DashboardRepository.fetchSummary` |
| `DashboardRootView.swift` | Root view; month picker toolbar, content switch on `viewState`, `SummaryTotalsRow`, `CategoryBreakdownRow`, `RecentTransactionRow` subviews |

## Data flow

There is no dedicated summary API endpoint. `DashboardRepository` fetches all transactions for the selected month (paginating through up to 200-item pages) and all categories concurrently via `async let`, then passes the raw data to the `nonisolated` free function `buildSummary` which computes:

- `totalExpense` / `totalIncome` — sum of minor-unit amounts by type
- `breakdowns` — per-category expense + income totals, sorted by expense descending
- `recentTransactions` — the 5 most recent transactions (API returns `.desc` order, so `prefix(5)` is used)
- `currency` — the most frequently occurring currency code in the month

## Navigation

Month changes are driven by a `Menu` in the toolbar bound to `model.selectedMonth`. `.task(id: model.selectedMonth)` cancels and restarts the load automatically on each change.

Tapping a category row calls `coordinator.showTransactions(with:)` pre-filtered to that category and month. The "See All" button in the Recent Transactions header navigates to all transactions for the month without a category filter.
