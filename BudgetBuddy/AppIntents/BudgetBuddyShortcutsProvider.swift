import AppIntents

struct BudgetBuddyShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTransactionIntent(),
            phrases: [
                "Add transaction in \(.applicationName)",
                "Create expense in \(.applicationName)",
            ],
            shortTitle: "Add Transaction",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: OpenTransactionsIntent(),
            phrases: [
                "Show transactions in \(.applicationName)",
                "Show expenses in \(.applicationName)",
            ],
            shortTitle: "Show Transactions",
            systemImageName: "list.bullet.rectangle"
        )
        AppShortcut(
            intent: OpenDashboardIntent(),
            phrases: [
                "Open dashboard in \(.applicationName)",
                "Show balance dashboard in \(.applicationName)",
            ],
            shortTitle: "Open Dashboard",
            systemImageName: "square.grid.2x2"
        )
        AppShortcut(
            intent: GetBalanceSummaryIntent(),
            phrases: [
                "What's my balance in \(.applicationName)",
                "Get my budget summary in \(.applicationName)",
            ],
            shortTitle: "Get Balance",
            systemImageName: "dollarsign.circle"
        )
    }
}
