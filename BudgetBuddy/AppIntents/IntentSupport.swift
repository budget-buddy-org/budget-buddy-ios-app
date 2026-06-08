import AppIntents
import BudgetBuddyContracts
import BudgetBuddyShared
import FactoryKit
import Foundation

nonisolated enum IntentAmountConversion {
    static func minorUnits(from value: Double) -> Int64? {
        let decimal = Decimal(value)
        var scaled = decimal * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        let number = NSDecimalNumber(decimal: rounded)
        guard number != .notANumber,
              number.compare(NSDecimalNumber(value: Int64.max)) != .orderedDescending,
              number.compare(NSDecimalNumber(value: Int64.min)) != .orderedAscending
        else {
            return nil
        }
        return number.int64Value
    }
}

nonisolated enum IntentBalanceSummaryFormatter {
    static func dialog(for summary: DashboardSummary, range: TimeRange) -> String {
        let net = summary.totalIncome - summary.totalExpense
        let netString = TransactionAmountFormatter.string(
            fromMinorUnits: net,
            currencyCode: summary.currency
        )
        let incomeString = TransactionAmountFormatter.string(
            fromMinorUnits: summary.totalIncome,
            currencyCode: summary.currency
        )
        let expenseString = TransactionAmountFormatter.string(
            fromMinorUnits: summary.totalExpense,
            currencyCode: summary.currency
        )
        return "\(range.title): balance \(netString), income \(incomeString), expense \(expenseString)."
    }
}

nonisolated enum BudgetBuddyIntentError: LocalizedError {
    case signInRequired
    case invalidAmount
    case unavailable(String)

    var errorDescription: String? {
        switch self {
        case .signInRequired:
            "Open BudgetBuddy and sign in to continue."
        case .invalidAmount:
            "Enter a valid amount."
        case .unavailable(let message):
            message
        }
    }
}

nonisolated enum AppIntentHandoffWriter {
    static func save(_ handoff: AppIntentHandoff) throws {
        try UserDefaultsAppIntentHandoffStore().save(handoff)
    }
}

nonisolated enum IntentCategoryLoader {
    static func entities() async throws -> [CategoryEntity] {
        let categories = try await Container.shared.categoriesRepository().fetchAll()
        return categories.map(CategoryEntity.init)
    }
}

nonisolated extension TransactionType {
    init?(intentKind: TransactionKind?) {
        guard let intentKind else { return nil }
        switch intentKind {
        case .expense:
            self = .expense
        case .income:
            self = .income
        }
    }
}
