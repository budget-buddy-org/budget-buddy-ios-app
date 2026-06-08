# WidgetExtension

Home-screen widgets and a Control Center control for BudgetBuddy.

## Files

| File | Purpose |
|------|---------|
| `WidgetExtensionBundle.swift` | `@main` entry point; declares all widgets |
| `BudgetWidgetProvider.swift` | Shared `TimelineProvider` + `TimelineEntry` used by all three home-screen widgets |
| `MonthlyBalanceWidget.swift` | Small widget — net balance for the current month |
| `SpendingSummaryWidget.swift` | Medium widget — income and expenses side by side |
| `RecentTransactionsWidget.swift` | Medium + large widget — last 3 or 5 transactions |
| `QuickAddControl.swift` | Control Center button — stages and opens the Add Transaction sheet |

Shared files added to **both** the main app and `WidgetExtension` targets:

| File | Location |
|------|----------|
| `DeepLink.swift` | `BudgetBuddyShared` |
| `AppIntentHandoff.swift` | `BudgetBuddyShared` |
| `WidgetSnapshot.swift` | `BudgetBuddy/Shared/` |
| `WidgetSnapshotStore.swift` | `BudgetBuddy/Shared/` |
| `TransactionAmountFormatter.swift` | `BudgetBuddy/SharedUI/` |

`WidgetSnapshot+DashboardSummary.swift` belongs to the **main app target only** — it references `DashboardSummary` and `TransactionType` from `BudgetBuddyContracts`, which must not link into the widget extension.

## Data flow

```
DashboardFeatureModel.reload()
  └── writes WidgetSnapshot → App Group container (widget-snapshot.json)
        └── calls WidgetCenter.shared.reloadAllTimelines()
              └── BudgetWidgetProvider.getTimeline()
                    └── reads WidgetSnapshot from App Group container
                          └── widget views render from WidgetSnapshot
```

### App Group

Both targets share the App Group `group.org.BudgetBuddy.shared`. `WidgetSnapshotStore` reads and writes `widget-snapshot.json` inside the group container, and `AppGroupAppIntentHandoffStore` uses the same group for one-shot app-opening handoffs.

### Refresh policy

Timelines contain a single entry. The next refresh is scheduled 15 minutes from now via `.after(refresh)`. The main app also calls `WidgetCenter.shared.reloadAllTimelines()` immediately after a successful Dashboard fetch, so widgets update without waiting for the 15-minute interval when the user opens the app.

### Missing / stale data

If `WidgetSnapshotStore.load()` returns `nil` (first launch, App Group not configured, decode error), all providers fall back to `WidgetSnapshot.placeholder` — zeroed amounts, empty transaction list. No crash.

## Widgets

### Monthly Balance (`.systemSmall`)

Displays the current-month net balance (`totalIncome − totalExpense`) in large text, color-coded green (positive) or red (negative). Taps open the Dashboard via `budgetbuddy://dashboard`.

### Spending Summary (`.systemMedium`)

Net balance at the top, with income and expenses in two columns below. Taps open the Dashboard via `budgetbuddy://dashboard`.

### Recent Transactions (`.systemMedium`, `.systemLarge`)

Lists the last 3 (medium) or 5 (large) transactions from `snapshot.recentTransactions`. Each row shows category name, date, and signed amount color-coded by income/expense. Each row is a `Link` to `budgetbuddy://transactions`; the widget-level `.widgetURL` also points there as a fallback.

### Quick Add (Control Center)

A `ControlWidget` (iOS 18+ Control Center). Uses `AppIntentControlConfiguration` with a widget-side `ControlConfigurationIntent` that stages `.addTransaction(AddTransactionPrefill())` in the shared App Group handoff store. `RootView` consumes that staged handoff through `RootCoordinator.consumeStagedAppIntentHandoffIfNeeded()`, which switches to the Transactions tab and sets `pendingAddTransaction = true`. `TransactionsRootView` consumes the flag on appear and calls `model.presentCreate()`.

## Key invariants

1. **No FactoryKit** — the widget extension must not access `Container.shared`. Widget data passes through `WidgetSnapshotStore`, and control launch handoffs pass through `AppGroupAppIntentHandoffStore`.
2. **No auth** — the extension has no Keychain entitlement. Never access `TokenStore` or `OIDCAuthCoordinator` from widget code.
3. **Minor units** — amounts in `WidgetSnapshot` are `Int64` minor units. Always format via `TransactionAmountFormatter.string(fromMinorUnits:currencyCode:)`.
4. **No BudgetBuddyContracts** — the contracts package must not link into the extension. Use only `WidgetSnapshot` types.
