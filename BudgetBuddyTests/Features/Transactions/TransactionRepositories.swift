import BudgetBuddyContracts
import Foundation
@testable import BudgetBuddy


struct EmptyTransactionsRepo: TransactionsRepository {
    func list(query: TransactionListQuery) async throws -> PaginatedTransactions {
        PaginatedTransactions(items: [], meta: PaginationMeta(page: 0, size: 20, total: 0))
    }
    func get(transactionID: UUID) async throws -> Transaction { throw AppError.transport("stub") }
    func create(draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func delete(transactionID: UUID) async throws {}
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}

struct EmptyCategoriesRepo: CategoriesRepository {
    func fetchFirstPage() async throws -> PaginatedCategories {
        PaginatedCategories(items: [], meta: PaginationMeta(page: 0, size: 20, total: 0))
    }
    func fetchPage(_ page: Int) async throws -> PaginatedCategories {
        PaginatedCategories(items: [], meta: PaginationMeta(page: page, size: 20, total: 0))
    }
    func fetchAll() async throws -> [BudgetBuddyContracts.Category] { [] }
    func get(categoryId: UUID) async throws -> BudgetBuddyContracts.Category { throw AppError.transport("stub") }
    func create(name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category {
        BudgetBuddyContracts.Category(id: UUID(), name: name)
    }
    func update(categoryId: UUID, name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category {
        BudgetBuddyContracts.Category(id: categoryId, name: name)
    }
    func delete(categoryId: UUID) async throws {}
}

struct FixedTransactionsRepo: TransactionsRepository {
    let items: [Transaction]

    func list(query: TransactionListQuery) async throws -> PaginatedTransactions {
        PaginatedTransactions(items: items, meta: PaginationMeta(page: 0, size: 20, total: Int64(items.count)))
    }
    func get(transactionID: UUID) async throws -> Transaction {
        guard let match = items.first(where: { $0.id == transactionID }) else {
            throw AppError.transport("not found")
        }
        return match
    }
    func create(draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func delete(transactionID: UUID) async throws {}
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}

struct AlwaysFailingTransactionsRepo: TransactionsRepository {
    func list(query: TransactionListQuery) async throws -> PaginatedTransactions {
        throw AppError.transport("Simulated failure")
    }
    func get(transactionID: UUID) async throws -> Transaction { throw AppError.transport("Simulated failure") }
    func create(draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("Simulated failure") }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("Simulated failure") }
    func delete(transactionID: UUID) async throws { throw AppError.transport("Simulated failure") }
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}

/// First call returns `firstItems`; subsequent calls return `laterItems`.
final class ToggleTransactionsRepo: TransactionsRepository, @unchecked Sendable {
    let firstItems: [Transaction]
    let laterItems: [Transaction]
    private var callCount = 0

    init(firstItems: [Transaction], laterItems: [Transaction]) {
        self.firstItems = firstItems
        self.laterItems = laterItems
    }

    func list(query: TransactionListQuery) async throws -> PaginatedTransactions {
        callCount += 1
        let items = callCount == 1 ? firstItems : laterItems
        return PaginatedTransactions(items: items, meta: PaginationMeta(page: 0, size: 20, total: Int64(items.count)))
    }
    func get(transactionID: UUID) async throws -> Transaction { throw AppError.transport("stub") }
    func create(draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func delete(transactionID: UUID) async throws {}
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}

/// Reports more items available than returned so `canLoadMore` becomes true.
struct SinglePageWithMoreRepo: TransactionsRepository {
    func list(query: TransactionListQuery) async throws -> PaginatedTransactions {
        PaginatedTransactions(
            items: [Transaction.preview],
            meta: PaginationMeta(page: 0, size: 20, total: 100)
        )
    }
    func get(transactionID: UUID) async throws -> Transaction { throw AppError.transport("stub") }
    func create(draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func delete(transactionID: UUID) async throws {}
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}

/// Holds a mutable backing store: `delete()` removes the item so subsequent `list()` calls
/// (e.g. the reload `confirmDelete` runs after a successful delete) reflect the deletion.
/// Reads delegate to a `FixedTransactionsRepo` snapshot of the current items so only the
/// mutating behavior lives here.
final class MutableTransactionsRepo: TransactionsRepository, @unchecked Sendable {
    private var items: [Transaction]
    private var snapshot: FixedTransactionsRepo { FixedTransactionsRepo(items: items) }

    init(items: [Transaction]) {
        self.items = items
    }

    func list(query: TransactionListQuery) async throws -> PaginatedTransactions {
        try await snapshot.list(query: query)
    }
    func get(transactionID: UUID) async throws -> Transaction {
        try await snapshot.get(transactionID: transactionID)
    }
    func create(draft: TransactionDraft) async throws -> Transaction { try await snapshot.create(draft: draft) }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction {
        try await snapshot.update(transactionID: transactionID, draft: draft)
    }
    func delete(transactionID: UUID) async throws {
        items.removeAll { $0.id == transactionID }
    }
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}

/// Records the most recent `list()` query so tests can assert how the model built it
/// (e.g. the default end-of-tomorrow cap). Returns an empty page.
final class QueryCapturingTransactionsRepo: TransactionsRepository, @unchecked Sendable {
    private(set) var lastQuery: TransactionListQuery?

    func list(query: TransactionListQuery) async throws -> PaginatedTransactions {
        lastQuery = query
        return PaginatedTransactions(items: [], meta: PaginationMeta(page: query.page, size: query.size, total: 0))
    }
    func get(transactionID: UUID) async throws -> Transaction { throw AppError.transport("stub") }
    func create(draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func delete(transactionID: UUID) async throws {}
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}

/// Returns items on `list()` but throws on `delete()`.
struct FailOnDeleteRepo: TransactionsRepository {
    let items: [Transaction]

    func list(query: TransactionListQuery) async throws -> PaginatedTransactions {
        PaginatedTransactions(items: items, meta: PaginationMeta(page: 0, size: 20, total: Int64(items.count)))
    }
    func get(transactionID: UUID) async throws -> Transaction { throw AppError.transport("stub") }
    func create(draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction { throw AppError.transport("stub") }
    func delete(transactionID: UUID) async throws { throw AppError.transport("Simulated delete failure") }
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}
