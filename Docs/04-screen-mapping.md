# Screen And Flow Mapping For Native

## Purpose

This document maps the current web experience to native screens and interactions. It describes the implemented `BudgetBuddy` app, translating web behavior into native patterns rather than direct UI copies.

## App Shell

### Current Web Behavior

- authenticated layout wrapper
- sidebar navigation on larger screens
- floating bottom navigation on mobile
- redirect to sign-in when the user is unauthenticated

### Native Implementation

- root auth gate that swaps between sign-in flow and the main application shell
- iPhone: `TabView` with three primary tabs (Dashboard / Transactions / Categories)
- iPad/macOS: `NavigationSplitView` with sidebar (Dashboard / Transactions / Categories / Charts)
- Settings: modal sheet triggered from a profile toolbar button (`person.crop.circle`), available from any screen
- Charts: opens from a button on the Dashboard (iPhone) or is in the sidebar (iPad/macOS)
- Search: contextual `Tab(role: .search)` pill on iPhone when on Transactions or Search section

Notes:

- destination restoration after login is preserved where practical
- browser redirect routes are not copied directly

## Dashboard

### Current Web Behavior

- month picker from January through the current month
- balance card
- income and expense summary cards
- expenses by category with bar visualization
- recent transactions list
- drill-down links into filtered transactions

### Native Implementation

- native month selection control suitable for quick switching
- summary cards or list sections that surface the same financial totals
- category breakdown visualization that supports drill-down into transaction filters
- recent transactions section that navigates into the transactions screen
- Charts button that opens the dedicated Charts screen (iPhone) or navigates to Charts in the sidebar (iPad/macOS)

Notes:

- current dashboard values are computed client-side because no summary endpoint exists
- the native implementation keeps that only as a temporary fallback if the contracts remain unchanged

## Charts

### Current Web Behavior

- no equivalent — this is a native-only feature

### Native Implementation

- time-range selector using `TimeRange` (this month / last month / 3 months / 6 months / year / all)
- currency picker using `CurrencyResolver` to determine the dominant currency from transactions
- category expense breakdown (pie and/or bar visualization)
- monthly income vs expense chart
- net balance trend chart
- daily spending chart

The Charts screen is opened from a button on the Dashboard (iPhone) or from the sidebar (iPad/macOS).

## Transactions

### Current Web Behavior

- paginated transaction list
- filters shown in a dialog
- add transaction dialog
- edit flow that fetches transaction detail before showing the populated editor
- delete flow
- filtered navigation targets from the dashboard
- tap to select and bulk-edit (redesigned on native)

### Native Implementation

- paginated transactions screen with filter state owned by the feature
- filters presented as a sheet, inspector, or dedicated subflow depending on platform
- add and edit transaction flows in sheets or detail presentations
- edit flow still fetches the latest detail before presenting editable data
- dedicated search tab: a contextual `Tab(role: .search)` pill appears when on Transactions or Search section, opening `TransactionSearchView` with its own `TransactionsFeatureModel` instance (fresh on each appearance; clears text and results on cancel or return to Transactions)
- tap-to-edit: tapping a transaction row opens the editor directly
- save-when-changed: the editor Save button is only enabled when the draft differs from the original

Notes:

- contract-aligned filters are preserved: category, date range, type, and sort order
- optimistic delete behavior is preserved where it remains safe and understandable
- dashboard-to-transactions drill-down behavior is a first-class requirement
- `TransactionDayList` groups transactions by day and handles stale day headers when the last transaction is deleted

## Categories

### Current Web Behavior

- paginated category list
- add category dialog
- edit category dialog
- explicit delete confirmation
- undo toast after delete that recreates the deleted category from a snapshot

### Native Implementation

- categories list screen with add and edit presentations
- explicit delete confirmation
- native feedback for create, update, and delete outcomes
- optional monthly budget field (displayed as a chip in the list, validated via `CategoryWrite.monthlyBudgetRule` through `SchemaValidation`)
- currency display for budget via `CurrencyResolver`

Notes:

- undo after delete is optional on native and is validated against platform expectations
- if kept, it is implemented as a local UX affordance, not as assumed server restore support

## Settings

### Current Web Behavior

- account section with profile link and sign out
- theme mode toggle
- primary hue slider
- font size control
- navigation label toggle
- glass effect toggle
- version and update section with reload action
- install prompt when supported

### Native Implementation

- account section with profile access when supported by the identity provider
- sign out action
- appearance settings that survive native product review
- version/build information for support
- settings accessed via a modal sheet triggered from the profile toolbar button, available from any screen

Notes:

- retained: theme mode, profile access, sign out, version/build visibility
- reconsidered: primary hue, font size override, nav label toggle, glass effect toggle
- dropped or redesigned: reload action and install prompt

## Offline, Errors, And Feedback

### Current Web Behavior

- offline banner
- API unavailable banner
- loading skeletons
- empty states
- toast-based success and error feedback

### Native Implementation

- app-level or screen-level status messaging for offline and API availability
- native loading and empty states on each feature screen
- consistent success and failure feedback patterns
- retry affordances for recoverable failures

Notes:

- the product behavior is preserved even if the visual treatment differs
