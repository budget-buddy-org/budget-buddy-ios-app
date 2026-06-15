#if DEBUG
import BudgetBuddyContracts
import FactoryKit
import Foundation

// MARK: - Mock repositories

nonisolated struct MockCategoriesRepository: CategoriesRepository {
    func fetchFirstPage() async throws -> PaginatedCategories { .preview }
    func fetchPage(_ page: Int) async throws -> PaginatedCategories { .preview }
    func fetchAll() async throws -> [BudgetBuddyContracts.Category] { BudgetBuddyContracts.Category.previewList }
    func get(categoryId: UUID) async throws -> BudgetBuddyContracts.Category {
        BudgetBuddyContracts.Category.previewList.first(where: { $0.id == categoryId })
            ?? .previewGroceries
    }
    func create(name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category {
        BudgetBuddyContracts.Category(id: UUID(), name: name, monthlyBudget: monthlyBudget)
    }
    func update(categoryId: UUID, name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category {
        BudgetBuddyContracts.Category(id: categoryId, name: name, monthlyBudget: monthlyBudget)
    }
    func delete(categoryId: UUID) async throws {}
}

nonisolated struct MockTransactionsRepository: TransactionsRepository {
    func list(query: TransactionListQuery) async throws -> PaginatedTransactions { .preview }
    func get(transactionID: UUID) async throws -> Transaction {
        Transaction.previewList.first(where: { $0.id == transactionID }) ?? .preview
    }
    func create(draft: TransactionDraft) async throws -> Transaction {
        Transaction(
            id: UUID(),
            categoryId: draft.categoryId ?? BudgetBuddyContracts.Category.previewGroceries.id,
            amount: draft.amountMinorUnits ?? 0,
            type: draft.type,
            currency: draft.currency,
            date: draft.date,
            description: draft.description
        )
    }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction {
        Transaction(
            id: transactionID,
            categoryId: draft.categoryId ?? BudgetBuddyContracts.Category.previewGroceries.id,
            amount: draft.amountMinorUnits ?? 0,
            type: draft.type,
            currency: draft.currency,
            date: draft.date,
            description: draft.description
        )
    }
    func delete(transactionID: UUID) async throws {}
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}

nonisolated struct MockDashboardRepository: DashboardRepository {
    func fetchSummary(in _: DateInterval?) async throws -> DashboardSummary { .preview }
}

nonisolated struct MockUserPreferencesRepository: UserPreferencesRepository {
    func fetchPreferences() async throws -> UserPreferences {
        UserPreferences(language: "en", currency: "USD", timezone: TimeZone.current.identifier)
    }
    func updatePreferences(_ write: UserPreferencesWrite) async throws -> UserPreferences {
        UserPreferences(language: write.language, currency: write.currency, timezone: write.timezone)
    }
}

// MARK: - Mock ConnectivityMonitor

final class MockConnectivityMonitor: ConnectivityMonitor, @unchecked Sendable {
    nonisolated init() {}
    var isConnected: Bool = true
    func startMonitoring() {}
    func stopMonitoring() {}
}

// MARK: - Container preview registration

extension Container {
    static func registerMocks() {
        shared.categoriesRepository.register { MockCategoriesRepository() }
        shared.transactionsRepository.register { MockTransactionsRepository() }
        shared.dashboardRepository.register { MockDashboardRepository() }
        shared.connectivityMonitor.register { MockConnectivityMonitor() }
        shared.userPreferencesRepository.register { MockUserPreferencesRepository() }
        // Rebuild shared stores so demo/preview runs share one in-memory source of truth.
        shared.categoryStore.register { CategoryStore(repository: MockCategoriesRepository()) }
        shared.userPreferencesStore.register { UserPreferencesStore(repository: MockUserPreferencesRepository()) }
    }
}
#endif
