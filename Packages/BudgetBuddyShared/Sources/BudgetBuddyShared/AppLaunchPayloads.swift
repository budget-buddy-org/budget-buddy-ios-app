import AppIntents
import Foundation

public enum TransactionKind: String, CaseIterable, Codable, Equatable, Sendable {
    case expense
    case income
}

extension TransactionKind: AppEnum {
    public static var typeDisplayRepresentation: TypeDisplayRepresentation { "Transaction Type" }

    public static var caseDisplayRepresentations: [TransactionKind: DisplayRepresentation] {
        [
            .expense: "Expense",
            .income: "Income",
        ]
    }
}

public struct TransactionsLaunchOptions: Codable, Equatable, Sendable {
    public var categoryId: UUID?
    public var timeRange: TimeRange?
    public var type: TransactionKind?

    public init(
        categoryId: UUID? = nil,
        timeRange: TimeRange? = nil,
        type: TransactionKind? = nil
    ) {
        self.categoryId = categoryId
        self.timeRange = timeRange
        self.type = type
    }

    public var isEmpty: Bool {
        categoryId == nil && timeRange == nil && type == nil
    }
}

public struct AddTransactionPrefill: Codable, Equatable, Sendable {
    public var categoryId: UUID?
    public var amountMinorUnits: Int64?
    public var type: TransactionKind?
    public var currency: String?
    public var date: Date?
    public var note: String?

    public init(
        categoryId: UUID? = nil,
        amountMinorUnits: Int64? = nil,
        type: TransactionKind? = nil,
        currency: String? = nil,
        date: Date? = nil,
        note: String? = nil
    ) {
        self.categoryId = categoryId
        self.amountMinorUnits = amountMinorUnits
        self.type = type
        self.currency = currency
        self.date = date
        self.note = note
    }

    public var isEmpty: Bool {
        categoryId == nil &&
        amountMinorUnits == nil &&
        type == nil &&
        currency == nil &&
        date == nil &&
        note == nil
    }
}
