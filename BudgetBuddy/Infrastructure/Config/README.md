# Infrastructure/Config

Runtime configuration for the native app.

## Keys

- `BUDGET_BUDDY_API_BASE_URL` — required; local deployment value is `http://localhost`
- `BUDGET_BUDDY_OIDC_ISSUER` — required; local deployment value is `http://localhost:8085`
- `BUDGET_BUDDY_OIDC_CLIENT_ID` — required; the native OIDC client registered in Zitadel
- `BUDGET_BUDDY_OIDC_SCOPES` — optional; defaults to `openid profile email offline_access`
- `BUDGET_BUDDY_CALLBACK_SCHEME` — optional; defaults to `budgetbuddy`

## Local setup

The target reads these values from the app bundle. The supported local workflow is:

1. Copy `Config/Development.sample.xcconfig` to `Config/Development.local.xcconfig`
2. Fill in the real `BUDGET_BUDDY_OIDC_CLIENT_ID`
3. Run the local deployment stack from the sibling `budget-buddy-deployment` repo

The app expects the current local deployment topology:

- API proxy: `http://localhost`
- Zitadel issuer: `http://localhost:8085`
- Native redirect URI: `budgetbuddy://auth/callback`

If required values are missing or invalid, bootstrap fails early and the app shows a configuration error instead of silently using obsolete localhost defaults.
