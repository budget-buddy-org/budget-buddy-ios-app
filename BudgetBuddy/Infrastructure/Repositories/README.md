# Infrastructure/Repositories

Data access layer. Each repository wraps the generated `BudgetBuddyContracts` API types behind a protocol that feature models depend on.

## Files

| File | Purpose |
|------|---------|
| `TransactionsRepository.swift` | `list`, `get`, `create`, `update`, `delete` over the transactions API; uses `TransactionListQuery` for pagination and filtering |
| `CategoriesRepository.swift` | `fetchAll`, `fetchFirstPage`, `fetchPage`, `get`, `create`, `update`, `delete` over the categories API |
| `DashboardRepository.swift` | Client-side aggregation — fetches all transactions and categories for a month, computes `DashboardSummary` (totals, category breakdowns, recent transactions) via a `nonisolated` free function |

## Patterns

- All methods are `async throws` and throw `AppError` (via `ErrorMapper.map`).
- Pagination uses a `page: Int, size: Int` cursor. `TransactionsRepository.list` wraps `TransactionListQuery`; repositories expose `fetchPage(_ page: Int)` helpers so feature models can implement infinite scroll without knowing query construction.
- `DashboardRepository` has no API endpoint — it aggregates client-side. `buildSummary` is `nonisolated` so the computation runs off the main actor.
- Live implementations are injected via FactoryKit and accept protocol-typed dependencies in their `init` for testability.
