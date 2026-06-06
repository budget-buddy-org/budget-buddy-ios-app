# Native App Migration Plan

## Status

As of June 2026: Phases 0–4 are complete. Phase 5 is in progress.

## Objective

Turn the current `BudgetBuddy` starter SwiftUI app into a real native client that reaches practical feature parity with the existing web app while staying aligned with the OpenAPI contracts.

## Starting Point

Current reality:

- `BudgetBuddy` is implemented as a native iOS and macOS app
- product behavior is referenced from `budget-buddy-web-app`
- API behavior is defined in `budget-buddy-contracts`

## Contract-Driven Constraints

The current native implementation operates within these API constraints:

- only categories and transactions endpoints exist
- collections are paginated with zero-based `page`
- bearer auth is required
- errors use RFC 9457 problem details
- amounts are integers in minor units
- transactions require `categoryId`, `amount`, `type`, `currency`, and `date`
- there is no dashboard summary endpoint yet

## Guiding Decisions

- use the web app as the product reference
- use the contracts repo as the API reference
- do not replicate browser or PWA mechanisms literally
- centralize auth, networking, and contract integration first
- keep dashboard implementation honest about current API limits
- use `FactoryKit` as the primary dependency-injection mechanism rather than inventing a custom long-lived container

## Phase 0: Replace The Starter Shape With Native App Foundations

**Status: Complete**

Goals:

- remove the SwiftData template assumptions that are unrelated to Budget Buddy
- define the native app structure, dependency composition, and root navigation model
- confirm supported platforms and minimum OS targets already implied by the project

Deliverables:

- root app structure suitable for authenticated and unauthenticated flows
- Factory-ready app bootstrap wiring for future shared service registration
- baseline folder and module organization for features and infrastructure

Exit criteria:

- the app structure is ready for auth and API integration work
- no product documentation implies that the starter template is meaningful domain code

Dependency note:

- Phase 0 establishes the app and root-coordinator structure that `FactoryKit` will plug into
- it does not require all runtime services to be registered yet

## Phase 1: Bootstrap, Auth, And Contracts Integration

**Status: Complete**

Goals:

- make the app capable of authenticating and calling the existing API

Deliverables:

- runtime configuration strategy for API base URL and OIDC settings
- native OIDC flow with secure token storage
- centralized token refresh approach
- Factory-based registration for shared app services and repositories
- shared authenticated API client
- integration of generated Swift contracts from `budget-buddy-contracts`
- shared error mapping for RFC 9457 problem details

Exit criteria:

- sign-in and sign-out work
- authenticated calls to categories or transactions succeed
- unauthenticated and expired-session behavior is handled consistently
- Factory registrations provide the real auth, API, and repository dependencies used by the app

## Phase 2: Transactions

**Status: Complete**

Transactions should be implemented first because they exercise most of the backend and UI patterns.

Deliverables:

- paginated transactions list
- filters for category, date range, type, and sort order
- add transaction flow
- edit transaction flow that fetches latest detail before editing
- delete transaction flow
- list refresh and invalidation behavior

Recommended behavior to preserve:

- explicit loading, empty, and failed states
- optimistic list updates for delete where safe
- deep link or in-app navigation support from dashboard drill-downs

Exit criteria:

- users can fully manage transactions against the live API
- pagination and filters behave consistently with the contracts

## Phase 3: Categories

**Status: Complete**

Deliverables:

- paginated categories list
- add category flow
- edit category flow
- delete category flow
- decision on whether to preserve undo after delete

Notes:

- if undo is kept, it should be treated as a local UX affordance rather than assumed server support
- category changes must flow through to transaction forms and dashboard labeling

Exit criteria:

- users can fully manage categories
- categories are usable throughout the rest of the app

## Phase 4: Dashboard

**Status: Complete**

Deliverables:

- month-based balance summary
- income and expense totals
- expense breakdown by category
- recent transactions
- navigation into filtered transaction views

Decision point:

- preferred: add a dashboard summary endpoint to the contracts and backend
- fallback: compute dashboard aggregates client-side from paginated transactions with explicit fetch caps and performance monitoring

The current web app uses bounded client-side aggregation. Native uses that temporarily, but it is treated as a parity bridge rather than the long-term architecture.

Exit criteria:

- dashboard values are accurate for the selected period
- drill-down navigation works
- performance is acceptable on iPhone, iPad, and macOS

## Phase 5: Settings, Resilience, And Polish

**Status: In progress**

Deliverables:

- native settings structure
- theme handling and any retained appearance preferences
- profile-link behavior if supported by the identity provider
- sign-out flow
- version/build visibility
- offline and API-unavailable messaging
- accessibility pass

Required review:

- decide which current web settings should not ship on native
- avoid carrying over browser-only features such as install prompts and reload actions unless a native equivalent is justified

Exit criteria:

- the app has coherent native settings
- resilience and accessibility expectations are met

## Backend And Contract Recommendations

The most valuable backend improvement for native is:

1. add a dashboard summary endpoint

Other useful contract or backend clarifications:

1. preserve stable pagination semantics
2. keep field-level validation errors well documented
3. extend contract coverage only when native requirements truly need it

## Risks

### Auth Complexity

The web app's redirect and silent-renew flow is browser-oriented. Native implementation uses different mechanics while preserving session continuity and predictable logout behavior.

### Dashboard Efficiency

Client-side aggregation is workable today because the web app bounds its fetch volume. That may not remain a good fit as data volume grows.

### Over-Porting Web Preferences

Settings such as install prompts, reload actions, nav label toggles, or visual-effect switches may not justify native complexity.
