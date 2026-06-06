# Budget Buddy Product Overview For Native Planning

## Purpose

The current Budget Buddy product is implemented as a React single-page app backed by the OpenAPI contract in `budget-buddy-contracts`.

The native `BudgetBuddy` iOS and macOS app is now implemented, providing feature parity with the web app while using native patterns for authentication, navigation, state ownership, and persistence. These notes document the behavior the native app preserves, the backend constraints it respects, and how web-specific mechanics are translated to native patterns.

## Sources Of Truth

- `budget-buddy-web-app` defines the product behavior
- `budget-buddy-contracts/specs/openapi.yaml` defines the API surface
- `BudgetBuddy` implements this behavior on iOS and macOS

## Current Product Areas

### Dashboard

The dashboard currently provides:

- month selection from January through the current month
- current-month or selected-month balance
- income and expense totals
- expense breakdown by category
- recent transactions
- links into filtered transaction views

Important constraint:

- there is no dashboard summary endpoint in the current contracts
- the web app computes totals client-side by fetching paginated transactions in batches for the selected date range
- the current web implementation caps "fetch all" aggregation at 10 pages of 200 items each as a safety limit

### Transactions

Transactions are the main domain surface. The current product supports:

- paginated list views
- filters by category, start date, end date, and type
- date sort order
- add transaction flow
- edit transaction flow that fetches the latest transaction detail before editing
- delete with optimistic cache updates

Current API constraints from the contracts:

- transactions are paginated with zero-based `page`
- `size` is capped by the contract
- required write fields are `categoryId`, `amount`, `type`, `currency`, and `date`
- amounts are stored in minor units
- transaction type is `EXPENSE` or `INCOME`

### Categories

Categories support:

- paginated list views
- add category
- edit category
- delete category
- lightweight undo after delete in the web app by recreating the deleted category from a local snapshot

The API currently exposes only CRUD for categories. There is no separate category analytics or hierarchy model.

### Settings

The current web settings surface includes:

- theme mode: light, dark, system
- primary color hue
- font size
- navigation label visibility
- glass effect toggle
- account/profile link
- sign out
- current app version
- manual reload
- install prompt when supported

These are not all equal native parity candidates.

### Authentication

The web app uses OIDC with:

- redirect-based sign-in
- silent renew
- persisted user session in browser storage
- centralized token attachment on API requests
- centralized 401 handling that redirects back to the identity provider
- restoration of the pre-login route via stored URL state

The native app preserves the behavior goals through native OIDC flows and Keychain-based token storage rather than replicating browser implementation details.

### Resilience And Status Messaging

The web app includes product-level resilience affordances:

- offline banner
- API unavailable banner
- screen skeletons and empty states
- screen-level error handling
- toast notifications for success and failure feedback

These are treated as real product requirements for the native app.

## API Reality To Preserve

The current contracts expose only two authenticated resource areas:

- categories
- transactions

The contracts do not currently define:

- dashboard summary endpoints
- account/profile endpoints
- settings endpoints

Authentication is bearer-token based, and error payloads use RFC 9457 problem details with optional field-level errors.

## Native Parity Guidance

### Good Candidates For Native Parity

- dashboard summaries and drill-down navigation
- transactions CRUD and filtering
- categories CRUD
- theme mode
- profile access when the identity provider supports it
- sign out
- version/build visibility
- offline and API availability messaging

### Candidates To Reconsider On Native

- primary hue customization
- custom font size controls
- nav label toggle
- glass effect toggle
- manual reload affordance
- install prompt

These features may be useful on the web because of browser constraints, PWA behavior, or custom styling choices. Native keeps only the preferences that materially improve the experience.

### Web-Only Behaviors To Translate, Not Copy

- browser redirect callback routes
- silent renew callback page
- runtime `/config.json`
- service worker and install prompt behavior
- URL query parameter persistence for filter state
- page reload as an update mechanism

## Implementation Principle

Treat the native app as a new client built from stable product concepts:

- authenticated shell
- dashboard
- transactions
- categories
- preferences

The native implementation stays contract-aligned with the current backend while using native patterns for authentication, navigation, and persistence.
