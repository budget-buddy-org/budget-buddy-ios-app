import AppIntents
import BudgetBuddyContracts
import BudgetBuddyShared
import FactoryKit
import Foundation

struct AddTransactionIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Transaction"
    static var description = IntentDescription("Open BudgetBuddy with a prefilled transaction draft.")
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Category")
    var category: CategoryEntity?

    @Parameter(title: "Amount")
    var amount: Double?

    @Parameter(title: "Type")
    var type: TransactionKind?

    @Parameter(title: "Currency")
    var currency: String?

    @Parameter(title: "Date")
    var date: Date?

    @Parameter(title: "Note")
    var note: String?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let amountMinorUnits: Int64?
        if let amount {
            guard let converted = IntentAmountConversion.minorUnits(from: amount) else {
                throw BudgetBuddyIntentError.invalidAmount
            }
            amountMinorUnits = converted
        } else {
            amountMinorUnits = nil
        }

        let prefill = AddTransactionPrefill(
            categoryId: category?.id,
            amountMinorUnits: amountMinorUnits,
            type: type,
            currency: currency,
            date: date,
            note: note
        )
        try AppIntentHandoffWriter.save(.addTransaction(prefill))
        return .result(dialog: "Opening BudgetBuddy.")
    }
}

struct OpenTransactionsIntent: AppIntent {
    static var title: LocalizedStringResource = "Show Transactions"
    static var description = IntentDescription("Open BudgetBuddy to the Transactions screen with optional filters.")
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Category")
    var category: CategoryEntity?

    @Parameter(title: "Time Range")
    var timeRange: TimeRange?

    @Parameter(title: "Type")
    var type: TransactionKind?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let options = TransactionsLaunchOptions(
            categoryId: category?.id,
            timeRange: timeRange,
            type: type
        )
        try AppIntentHandoffWriter.save(.openTransactions(options))
        return .result(dialog: "Opening BudgetBuddy.")
    }
}

struct OpenDashboardIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Dashboard"
    static var description = IntentDescription("Open BudgetBuddy to the Dashboard for a chosen time range.")
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Time Range", default: TimeRange.thisMonth)
    var timeRange: TimeRange

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try AppIntentHandoffWriter.save(.openDashboard(range: timeRange))
        return .result(dialog: "Opening BudgetBuddy.")
    }
}

struct GetBalanceSummaryIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Balance Summary"
    static var description = IntentDescription("Get the current balance, income, and expense totals from BudgetBuddy.")

    @Parameter(title: "Time Range", default: TimeRange.thisMonth)
    var timeRange: TimeRange

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let authCoordinator = Container.shared.authCoordinator()
        do {
            guard try await authCoordinator.validAccessToken() != nil else {
                throw BudgetBuddyIntentError.signInRequired
            }
        } catch {
            throw BudgetBuddyIntentError.signInRequired
        }

        do {
            let summary = try await Container.shared.dashboardRepository()
                .fetchSummary(in: timeRange.interval())
            let dialog: IntentDialog = "\(IntentBalanceSummaryFormatter.dialog(for: summary, range: timeRange))"
            return .result(dialog: dialog)
        } catch {
            throw BudgetBuddyIntentError.unavailable("Open BudgetBuddy and sign in to refresh your account data.")
        }
    }
}
