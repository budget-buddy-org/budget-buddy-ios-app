# App

The app entry point and top-level coordination layer.

## Files

| File | Purpose |
|------|---------|
| `BudgetBuddyApp.swift` | `@main` entry point; creates `RootCoordinator` and starts the app |
| `AppBootstrapper.swift` | Runs async startup work: loads config, configures OIDC, restores session |
| `AppContainer.swift` | FactoryKit `Container` extension — registers all singletons (auth, API client, repositories, preferences, connectivity) |
| `AppDependencies.swift` | Value type carrying the result of a successful bootstrap (config, initial auth state) |
| `RootCoordinator.swift` | Central coordinator: session state, tab selection, cross-feature navigation, connectivity monitor |
| `RootView.swift` | Top-level view; switches between authenticated shell and sign-in based on `sessionState`; applies theme via `@AppStorage` |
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

## Local native config

The app does not ship live localhost defaults. Create `Config/Development.local.xcconfig` from `Config/Development.sample.xcconfig` and provide:

- `API_BASE_URL = http://localhost`
- `OIDC_ISSUER = http://localhost:8085`
- `OIDC_CLIENT_ID = <native-zitadel-client-id>`

`CALLBACK_SCHEME` defaults to `budgetbuddy`, and the app expects the native redirect URI `budgetbuddy://auth/callback` to be registered on the OIDC client.

At runtime, users can override only `API_BASE_URL` and `OIDC_ISSUER` from the signed-out screen or Settings. Those overrides are stored in `UserDefaults`, applied immediately, and force a sign-out so the next session uses the selected environment.
