import Foundation

public struct WidgetSnapshot: Codable, Sendable {
    public let currency: String
    public let totalIncome: Int64
    public let totalExpense: Int64
    public let recentTransactions: [RecentTx]
    public let updatedAt: Date

    public init(
        currency: String,
        totalIncome: Int64,
        totalExpense: Int64,
        recentTransactions: [RecentTx],
        updatedAt: Date
    ) {
        self.currency = currency
        self.totalIncome = totalIncome
        self.totalExpense = totalExpense
        self.recentTransactions = recentTransactions
        self.updatedAt = updatedAt
    }

    public struct RecentTx: Codable, Sendable, Identifiable {
        public let id: UUID
        public let date: Date
        public let description: String?
        public let amount: Int64
        public let isExpense: Bool
        public let categoryName: String
        public let currency: String

        public init(
            id: UUID,
            date: Date,
            description: String?,
            amount: Int64,
            isExpense: Bool,
            categoryName: String,
            currency: String
        ) {
            self.id = id
            self.date = date
            self.description = description
            self.amount = amount
            self.isExpense = isExpense
            self.categoryName = categoryName
            self.currency = currency
        }
    }

    public static let placeholder = WidgetSnapshot(
        currency: "USD",
        totalIncome: 0,
        totalExpense: 0,
        recentTransactions: [],
        updatedAt: .distantPast
    )
}
