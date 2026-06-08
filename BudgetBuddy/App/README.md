# App

The app entry point and top-level coordination layer.

## Files

| File | Purpose |
|------|---------|
| `BudgetBuddyApp.swift` | `@main` entry point; starts the app |
| `DeepLink.swift` | Typed enum for all inbound URL deep links; see **Deep Linking** below |
| `AppBootstrapper.swift` | Runs async startup work: loads config, configures OIDC, restores session |
| `AppContainer.swift` | FactoryKit `Container` extension — registers all singletons (auth, API client, repositories, preferences, connectivity) |
| `AppDependencies.swift` | Value type carrying the result of a successful bootstrap (config, initial auth state) |
| `RootCoordinator.swift` | Central coordinator: session state, tab selection, cross-feature navigation, connectivity monitor |
| `RootView.swift` | Top-level view; switches between authenticated shell and sign-in based on `sessionState`; applies theme via `@AppStorage` |
| `AppIntentHandoffStore.swift` | App-side staged handoff store with App Group primary storage and UserDefaults fallback |
| `AppShellView.swift` | Authenticated shell: tab bar / sidebar navigation + offline banner overlay |
| `LaunchScreenView.swift` | Shown during `bootstrapPhase == .launching` |
| `SignInPlaceholderView.swift` | Shown when `sessionState == .signedOut` or `.sessionExpired` |

## Flow

```
BudgetBuddyApp
  └── RootView
        ├── LaunchScreenView          (bootstrapPhase == .launching)
        ├── SignInPlaceholderView      (sessionState == .signedOut / .sessionExpired)
        └── AppShellView              (sessionState == .authenticated)
              └── TabView / NavigationSplitView
                    ├── DashboardRootView
                    ├── TransactionsRootView
                    ├── CategoriesRootView
                    └── SettingsRootView
```

## Cross-feature navigation

`RootCoordinator.showTransactions(with:)` stores a `TransactionsFeatureModel.Filters` value and switches `selectedSection` to `.transactions`. `TransactionsRootView` calls `coordinator.consumePendingTransactionsFilters()` on appear to pick up pre-applied filters (used by the dashboard drill-down).

## Deep Linking

All inbound URLs are routed through the `DeepLink` enum ([`DeepLink.swift`](DeepLink.swift)), which is the single source of truth for the `budgetbuddy://` scheme.

### URL format

```
budgetbuddy://<host>
```

| Case | URL | Action |
|------|-----|--------|
| `.dashboard` | `budgetbuddy://dashboard` | Switch to Dashboard tab |
| `.transactions` | `budgetbuddy://transactions` | Switch to Transactions tab |
| `.filteredTransactions` | `budgetbuddy://transactions?categoryId=<uuid>&range=<range>&type=<expense|income>` | Switch to Transactions tab and pre-apply filters |
| `.addTransaction` | `budgetbuddy://add-transaction` | Switch to Transactions tab and open the Add Transaction sheet |
| `.prefilledAddTransaction` | `budgetbuddy://add-transaction?categoryId=<uuid>&amount=<minorUnits>&type=<expense|income>&currency=<code>&date=<iso8601>&note=<text>` | Switch to Transactions tab and open a prefilled Add Transaction sheet |

The OIDC auth callback (`budgetbuddy://auth/callback`) is handled separately by `ASWebAuthenticationSession` before `.onOpenURL` fires, so `DeepLink(url:)` returning `nil` for host `auth` causes no collision.

### Handling

`RootView` catches inbound URLs via `.onOpenURL` and delegates to `RootCoordinator.handle(_:)`:

```swift
.onOpenURL { url in
    guard let link = DeepLink(url: url) else { return }
    coordinator.handle(link)
}
```

`RootCoordinator.handle(_:)` updates `selectedSection` immediately. It stages any pending dashboard range, transaction filters, or add-transaction prefill on the coordinator, then the destination screen consumes that state once on appearance.

`TransactionsRootView` applies this in order:
- pre-applied filters from `consumePendingTransactionsFilters()`
- a prefilled create flow from `consumePendingAddTransactionPrefill()`
- the plain quick-add flag from `consumePendingAddTransaction()`

App Shortcuts and the Quick Add control stage app-opening work through `AppIntentHandoffStore`, and `RootView` consumes that staged handoff whenever the scene becomes active.

### Adding a new deep link destination

1. Add a case to `DeepLink` with its host string.
2. Handle the new case in `RootCoordinator.handle(_:)`.
3. Reset any pending state in `RootCoordinator.resetSignedInState()`.
4. If the destination is a widget tap target, update `widgetURL(...)` or `Link(destination:)` in the relevant widget view.

## Local native config

The app does not ship live localhost defaults. Create `Config/Development.local.xcconfig` from `Config/Development.sample.xcconfig` and provide:

- `API_BASE_URL = http://localhost`
- `OIDC_ISSUER = http://localhost:8085`
- `OIDC_CLIENT_ID = <native-zitadel-client-id>`

`CALLBACK_SCHEME` defaults to `budgetbuddy`, and the app expects the native redirect URI `budgetbuddy://auth/callback` to be registered on the OIDC client.

At runtime, users can override only `API_BASE_URL` and `OIDC_ISSUER` from the signed-out screen or Settings. Those overrides are stored in `UserDefaults`, applied immediately, and force a sign-out so the next session uses the selected environment.
