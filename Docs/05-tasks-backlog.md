# Native App Tasks Backlog

This document is the execution checklist for the native Budget Buddy app plan. Use it to track implementation progress directly in git as work moves from not started to completed.

Status legend:

- [ ] not started
- [x] completed

## Phase 0: Starter App Replacement And Foundations

- [x] Remove the starter SwiftData item-list domain code that does not belong to Budget Buddy
- [x] Define the root app structure for authenticated and unauthenticated flows
- [x] Introduce app bootstrap wiring that a future Factory-based service graph can plug into
- [x] Establish baseline folders or groups for app, infrastructure, features, and shared UI
- [x] Confirm the primary navigation model for iPhone, iPad, and macOS from the existing project targets

## Phase 1: Bootstrap, Auth, And Contracts Integration

- [x] Define a runtime configuration strategy for API base URL and OIDC settings
- [x] Implement a native OIDC sign-in flow suitable for iPhone, iPad, and macOS
- [x] Add secure token persistence using Keychain-backed storage
- [x] Implement centralized token refresh handling
- [x] Register shared auth, API, and repository services through FactoryKit
- [x] Add a shared authenticated API client with bearer-token injection
- [x] Integrate the generated Swift contracts from `budget-buddy-contracts`
- [x] Decode RFC 9457 problem details into shared native error types
- [x] Implement consistent sign-out and expired-session handling
- [ ] Verify authenticated calls to categories and transactions succeed through the shared client

## Phase 2: Transactions

- [x] Implement the paginated transactions list screen
- [x] Implement filter state for category, date range, type, and sort order
- [x] Implement transaction loading, empty, and error states
- [x] Implement the add transaction flow
- [x] Implement the edit transaction flow with detail fetch before editing
- [x] Implement the delete transaction flow
- [x] Add list invalidation and refresh behavior after transaction mutations
- [x] Add optimistic delete behavior where it remains safe and understandable
- [ ] Implement dashboard drill-down navigation into filtered transaction views
- [ ] Verify transaction amount handling uses minor units consistently in display and editing

## Phase 3: Categories

- [ ] Implement the paginated categories list screen
- [ ] Implement the add category flow
- [ ] Implement the edit category flow
- [ ] Implement explicit delete confirmation for categories
- [ ] Decide whether category delete undo should exist on native
- [ ] Implement category delete behavior
- [ ] Implement category delete undo behavior if the native UX decision keeps it
- [ ] Propagate category changes into transaction forms and dashboard labeling
- [ ] Implement category loading, empty, and error states

## Phase 4: Dashboard

- [ ] Implement the dashboard month-selection flow
- [ ] Implement balance, income, and expense summary presentation
- [ ] Implement expense breakdown by category
- [ ] Implement recent transactions on the dashboard
- [ ] Implement dashboard navigation into filtered transaction views
- [ ] Add support for a contract-backed summary endpoint if it becomes available
- [ ] Implement a fallback dashboard aggregation path over paginated transactions with explicit fetch caps
- [ ] Verify dashboard calculations remain accurate for the selected period
- [ ] Review dashboard performance on iPhone, iPad, and macOS

## Phase 5: Settings, Resilience, And Polish

- [ ] Define the native settings structure
- [ ] Implement theme mode support if retained for native
- [ ] Decide which web appearance preferences should be kept, redesigned, or dropped
- [ ] Implement supported appearance preferences after the native settings review
- [ ] Implement profile-link behavior if supported by the identity provider
- [ ] Implement sign-out access from settings
- [ ] Surface version or build information for support workflows
- [ ] Implement offline status messaging
- [ ] Implement API-unavailable status messaging
- [ ] Standardize success and error feedback patterns across feature flows
- [ ] Complete an accessibility review of primary flows

## Cross-Cutting And Follow-Up

- [ ] Keep the native implementation aligned with the current contracts as they evolve
- [ ] Revisit the backlog when dashboard contracts or auth requirements change
- [ ] Review web-only behaviors and confirm they are translated or dropped intentionally
- [ ] Keep documentation synchronized with completed implementation milestones
