# Budget Buddy

**A native SwiftUI spending overview for iPhone, iPad, and Mac.**

![Budget Buddy dashboard with synthetic data](assets/portfolio-dashboard-synthetic.jpg)

> Portfolio preview. This screenshot uses generated sample data. Budget Buddy is not currently an App Store release, and this repository does not provide a public demo account or supported local demo.

## The product story

Budget Buddy brings monthly totals, category spending, recent transactions, and charts into one native experience. The main flow connects an overview to the underlying activity: start on Dashboard, open a category or transaction, then visit Charts to compare trends for a period.

This flow explores a product question: can a clear monthly overview help people understand where their money went and trace a category total back to individual entries? The project has no customer outcome metrics, so this portfolio does not claim improvements to adoption, savings, or retention.

## What the preview shows

- Monthly net balance, income, and expenses
- Spending grouped by category
- Recent transactions from the selected period
- Navigation from category totals toward transaction detail
- A consistent month-navigation pattern on Dashboard and Charts

All visible amounts and transaction descriptions are generated sample data, not customer records.

## How we worked

I built the native client with another product engineer. We worked in small feature slices and reviewed each other's pull requests. We aligned the month-navigation controls used by Dashboard and Charts and reviewed amount entry and currency precision together. The app keeps monetary values in integer minor units, such as cents, and formats them at the display boundary.

## Architecture

Feature models own screen state, repositories own API access and pagination, and shared Swift packages hold the small set of domain types needed by both the app and widget extension.

```mermaid
flowchart LR
    Views[SwiftUI screens] --> Models[Feature models]
    Models --> Repos[Repositories]
    Repos --> Client[Authenticated contracts client]
    Client --> API[Budget Buddy API]
    Views --> Shared[Shared domain and UI packages]
    Widget[Widget extension] --> Shared
    Shared --> Snapshot[App Group widget snapshot]
```

### Engineering choices

- **Native navigation:** Dashboard, Transactions, Categories, and Charts use platform navigation patterns across compact and wide layouts.
- **Money precision:** amounts remain integer minor units in domain and API models; formatting happens when values reach the UI.
- **Clear data ownership:** repositories mediate server access and pagination; feature models present loading, empty, loaded, and error states.
- **Small widget boundary:** the widget reads a compact shared snapshot rather than depending on the app's authentication or API stack.

## Follow-up work

- [Finish cold-start account isolation and credential recovery](https://github.com/budget-buddy-org/budget-buddy-ios-portfolio/issues/7).
- [Verify Shortcuts, Keychain, and widget behavior on a signed device](https://github.com/budget-buddy-org/budget-buddy-ios-portfolio/issues/5).
- [Complete privacy and App Store release checklist](https://github.com/budget-buddy-org/budget-buddy-ios-portfolio/issues/4).
- [Confirm source and preview asset license](https://github.com/budget-buddy-org/budget-buddy-ios-portfolio/issues/6).

## Scope

This repository is a portfolio preview, not a released product. It contains no production service configuration or real user data. App Store availability and physical-device behavior are not claimed.
