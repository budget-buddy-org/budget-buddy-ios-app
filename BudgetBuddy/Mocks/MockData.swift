#if DEBUG
import BudgetBuddyContracts
import Foundation

// MARK: - Category mock data

extension BudgetBuddyContracts.Category {
    nonisolated static let previewGroceries = BudgetBuddyContracts.Category(
        id: UUID(uuidString: "00000001-0000-0000-0000-000000000000")!,
        name: "Groceries"
    )
    nonisolated static let previewTransport = BudgetBuddyContracts.Category(
        id: UUID(uuidString: "00000002-0000-0000-0000-000000000000")!,
        name: "Transport"
    )
    nonisolated static let previewDining = BudgetBuddyContracts.Category(
        id: UUID(uuidString: "00000003-0000-0000-0000-000000000000")!,
        name: "Dining Out"
    )
    nonisolated static let previewEntertainment = BudgetBuddyContracts.Category(
        id: UUID(uuidString: "00000004-0000-0000-0000-000000000000")!,
        name: "Entertainment"
    )
    nonisolated static let previewUtilities = BudgetBuddyContracts.Category(
        id: UUID(uuidString: "00000005-0000-0000-0000-000000000000")!,
        name: "Utilities"
    )

    nonisolated static let previewList: [BudgetBuddyContracts.Category] = [
        .previewGroceries, .previewTransport, .previewDining,
        .previewEntertainment, .previewUtilities
    ]
}

// MARK: - Transaction mock data

extension Transaction {
    nonisolated static let preview = Transaction(
        id: UUID(uuidString: "10000001-0000-0000-0000-000000000000")!,
        categoryId: BudgetBuddyContracts.Category.previewGroceries.id,
        amount: 4299,
        type: .expense,
        currency: "USD",
        date: .now,
        description: "Weekly groceries"
    )

    nonisolated static let previewList: [Transaction] = [
        Transaction(
            id: UUID(uuidString: "10000001-0000-0000-0000-000000000000")!,
            categoryId: BudgetBuddyContracts.Category.previewGroceries.id,
            amount: 4299, type: .expense, currency: "USD",
            date: .now, description: "Weekly groceries"
        ),
        // A second transaction dated today so the newest day group holds more than one row.
        // This mirrors real data (multiple transactions per day) and guards the swipe-to-delete
        // path: removing a row from a *surviving* day section is the case that regressed in #73's
        // wake (see TransactionRow.swipeActions and TransactionListUITests).
        Transaction(
            id: UUID(uuidString: "10000007-0000-0000-0000-000000000000")!,
            categoryId: BudgetBuddyContracts.Category.previewDining.id,
            amount: 650, type: .expense, currency: "USD",
            date: .now, description: "Morning coffee"
        ),
        Transaction(
            id: UUID(uuidString: "10000002-0000-0000-0000-000000000000")!,
            categoryId: BudgetBuddyContracts.Category.previewTransport.id,
            amount: 2500, type: .expense, currency: "USD",
            date: .now.addingTimeInterval(-86400), description: "Bus pass"
        ),
        Transaction(
            id: UUID(uuidString: "10000003-0000-0000-0000-000000000000")!,
            categoryId: BudgetBuddyContracts.Category.previewDining.id,
            amount: 3800, type: .expense, currency: "USD",
            date: .now.addingTimeInterval(-86400 * 2), description: "Dinner out"
        ),
        Transaction(
            id: UUID(uuidString: "10000004-0000-0000-0000-000000000000")!,
            categoryId: BudgetBuddyContracts.Category.previewGroceries.id,
            amount: 500_000, type: .income, currency: "USD",
            date: .now.addingTimeInterval(-86400 * 3), description: "Monthly salary"
        ),
        Transaction(
            id: UUID(uuidString: "10000005-0000-0000-0000-000000000000")!,
            categoryId: BudgetBuddyContracts.Category.previewEntertainment.id,
            amount: 1499, type: .expense, currency: "USD",
            date: .now.addingTimeInterval(-86400 * 4), description: "Streaming subscription"
        ),
        Transaction(
            id: UUID(uuidString: "10000006-0000-0000-0000-000000000000")!,
            categoryId: BudgetBuddyContracts.Category.previewUtilities.id,
            amount: 8500, type: .expense, currency: "USD",
            date: .now.addingTimeInterval(-86400 * 5), description: "Electricity bill"
        ),
    ]
}

// MARK: - Pagination mock data

extension PaginationMeta {
    static func preview(total: Int64) -> PaginationMeta {
        PaginationMeta(page: 0, size: 20, total: total)
    }
}

extension PaginatedCategories {
    nonisolated static let preview = PaginatedCategories(
        items: BudgetBuddyContracts.Category.previewList,
        meta: PaginationMeta(page: 0, size: 20, total: Int64(BudgetBuddyContracts.Category.previewList.count))
    )
}

extension PaginatedTransactions {
    nonisolated static let preview = PaginatedTransactions(
        items: Transaction.previewList,
        meta: PaginationMeta(page: 0, size: 20, total: Int64(Transaction.previewList.count))
    )
}

// MARK: - DashboardSummary mock data

extension DashboardSummary {
    nonisolated static let preview: DashboardSummary = {
        let interval = Calendar.current.dateInterval(of: .month, for: .now)
        let breakdowns: [CategoryBreakdown] = [
            CategoryBreakdown(
                categoryId: BudgetBuddyContracts.Category.previewGroceries.id,
                categoryName: "Groceries",
                totalExpense: 8799,
                totalIncome: 0
            ),
            CategoryBreakdown(
                categoryId: BudgetBuddyContracts.Category.previewTransport.id,
                categoryName: "Transport",
                totalExpense: 2500,
                totalIncome: 0
            ),
            CategoryBreakdown(
                categoryId: BudgetBuddyContracts.Category.previewDining.id,
                categoryName: "Dining Out",
                totalExpense: 3800,
                totalIncome: 0
            ),
            CategoryBreakdown(
                categoryId: BudgetBuddyContracts.Category.previewEntertainment.id,
                categoryName: "Entertainment",
                totalExpense: 1499,
                totalIncome: 0
            ),
            CategoryBreakdown(
                categoryId: BudgetBuddyContracts.Category.previewUtilities.id,
                categoryName: "Utilities",
                totalExpense: 8500,
                totalIncome: 0
            ),
        ]
        let recent = Transaction.previewList.prefix(5).map { tx in
            RecentTransaction(
                id: tx.id,
                date: tx.date,
                description: tx.description,
                amount: tx.amount,
                type: tx.type,
                currency: tx.currency,
                categoryName: BudgetBuddyContracts.Category.previewList
                    .first(where: { $0.id == tx.categoryId })?.name ?? "Unknown"
            )
        }
        return DashboardSummary(
            interval: interval,
            totalExpense: 25_098,
            totalIncome: 500_000,
            currency: "USD",
            breakdowns: breakdowns,
            recentTransactions: Array(recent)
        )
    }()
}
#endif
