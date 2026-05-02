# Screen And Flow Mapping For Native

## Purpose

This document maps the current web experience to proposed native screens and interactions. It is a planning document for a future native implementation, not a description of the current `BudgetBuddy` app.

## App Shell

### Current Web Behavior

- authenticated layout wrapper
- sidebar navigation on larger screens
- floating bottom navigation on mobile
- redirect to sign-in when the user is unauthenticated

### Proposed Native Mapping

- root auth gate that swaps between sign-in flow and the main application shell
- `TabView` on iPhone
- `NavigationSplitView` on iPad and macOS

Notes:

- preserve destination restoration after login where practical
- do not copy browser redirect routes directly

## Dashboard

### Current Web Behavior

- month picker from January through the current month
- balance card
- income and expense summary cards
- expenses by category with bar visualization
- recent transactions list
- drill-down links into filtered transactions

### Proposed Native Mapping

- native month selection control suitable for quick switching
- summary cards or list sections that surface the same financial totals
- category breakdown visualization that supports drill-down into transaction filters
- recent transactions section that navigates into the transactions screen

Notes:

- current dashboard values are computed client-side because no summary endpoint exists
- the native implementation should keep that only as a temporary fallback if the contracts remain unchanged

## Transactions

### Current Web Behavior

- paginated transaction list
- filters shown in a dialog
- add transaction dialog
- edit flow that fetches transaction detail before showing the populated editor
- delete flow
- filtered navigation targets from the dashboard

### Proposed Native Mapping

- paginated transactions screen with filter state owned by the feature
- filters presented as a sheet, inspector, or dedicated subflow depending on platform
- add and edit transaction flows in sheets or detail presentations
- edit flow should still fetch the latest detail before presenting editable data

Notes:

- preserve contract-aligned filters: category, date range, type, and sort order
- preserve optimistic delete behavior where it remains safe and understandable
- keep dashboard-to-transactions drill-down behavior as a first-class requirement

## Categories

### Current Web Behavior

- paginated category list
- add category dialog
- edit category dialog
- explicit delete confirmation
- undo toast after delete that recreates the deleted category from a snapshot

### Proposed Native Mapping

- categories list screen with add and edit presentations
- explicit delete confirmation
- native feedback for create, update, and delete outcomes

Notes:

- undo after delete is optional on native and should be validated against platform expectations
- if kept, it should be implemented as a local UX affordance, not as assumed server restore support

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

### Proposed Native Mapping

- account section with profile access when supported by the identity provider
- sign out action
- appearance settings that survive native product review
- version/build information for support

Notes:

- likely keep: theme mode, profile access, sign out, version/build visibility
- reconsider: primary hue, font size override, nav label toggle, glass effect toggle
- likely drop or redesign: reload action and install prompt

## Offline, Errors, And Feedback

### Current Web Behavior

- offline banner
- API unavailable banner
- loading skeletons
- empty states
- toast-based success and error feedback

### Proposed Native Mapping

- app-level or screen-level status messaging for offline and API availability
- native loading and empty states on each feature screen
- consistent success and failure feedback patterns
- retry affordances for recoverable failures

Notes:

- preserve the product behavior even if the visual treatment differs

## Contract Awareness In UI Flows

Native screens must account for the current contracts:

- only transactions and categories are backed by API resources today
- transaction writes require `categoryId`, `amount`, `type`, `currency`, and `date`
- amounts are minor units and need formatting for display and editing
- list screens are paginated with zero-based `page`
- there is no dashboard endpoint, no profile endpoint, and no settings endpoint

## Current-State Reminder

At the moment, the native `BudgetBuddy` target does not implement these screens or flows. This document exists to map the current web product into a future native design without implying implementation parity today.
