# BudgetBuddy iOS Docs

`BudgetBuddy` currently contains the default SwiftUI multiplatform starter app created by Xcode. It is not yet a functional Budget Buddy client.

This folder's documentation is the planning and specification set for building the native app against the existing product and API sources of truth:

- the web product in `budget-buddy-web-app`
- the API contract in `budget-buddy-contracts/specs/openapi.yaml`

Use these documents to guide the native implementation while keeping a clear distinction between:

- current native reality: starter SwiftUI scaffold only
- target native design: proposed architecture, screen mapping, and migration order

Documents:

- `01-overview.md` — current product behavior, API constraints, and native parity candidates
- `02-swiftui-architecture.md` — target SwiftUI architecture for the future native app
- `03-migration-plan.md` — phased implementation plan from starter app to usable native client
- `04-screen-mapping.md` — mapping from current web flows to proposed native screens and interactions
- `05-tasks-backlog.md` — execution checklist for tracking completion across native implementation phases
