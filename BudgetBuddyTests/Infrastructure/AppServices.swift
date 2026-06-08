import BudgetBuddyContracts
import BudgetBuddyShared
import Foundation
@testable import BudgetBuddy

actor SpyAuthCoordinator: AuthCoordinator {
    private(set) var state: AuthState = .signedOut
    private(set) var signOutCallCount = 0
    private(set) var lastConfiguredRuntimeConfig: AppRuntimeConfig?

    func configure(with config: AppRuntimeConfig) async {
        lastConfiguredRuntimeConfig = config
    }

    func restoreSession() async throws -> AuthState {
        state
    }

    func signIn() async throws {
        state = .signedIn
    }

    func signOut() async {
        signOutCallCount += 1
        state = .signedOut
    }

    func validAccessToken() async throws -> String? {
        nil
    }

    func handleUnauthorizedResponse() async -> Bool {
        false
    }
}

struct StubCategoriesRepository: CategoriesRepository {
    func fetchFirstPage() async throws -> PaginatedCategories { .preview }
    func fetchPage(_ page: Int) async throws -> PaginatedCategories { .preview }
    func fetchAll() async throws -> [BudgetBuddyContracts.Category] { [] }
    func get(categoryId: UUID) async throws -> BudgetBuddyContracts.Category { .previewGroceries }
    func create(name: String, monthlyBudget _: Int64?) async throws -> BudgetBuddyContracts.Category { .previewGroceries }
    func update(categoryId: UUID, name: String, monthlyBudget _: Int64?) async throws -> BudgetBuddyContracts.Category { .previewGroceries }
    func delete(categoryId: UUID) async throws {}
}

struct StubTransactionsRepository: TransactionsRepository {
    func list(query: TransactionListQuery) async throws -> PaginatedTransactions { .preview }
    func get(transactionID: UUID) async throws -> Transaction { .preview }
    func create(draft: TransactionDraft) async throws -> Transaction { .preview }
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction { .preview }
    func delete(transactionID: UUID) async throws {}
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery { query }
}

final class StubConnectivityMonitor: ConnectivityMonitor, @unchecked Sendable {
    var isConnected: Bool = true
    func startMonitoring() {}
    func stopMonitoring() {}
}

final class StubAppIntentHandoffStore: AppIntentHandoffStoring, @unchecked Sendable {
    var handoff: AppIntentHandoff?

    func save(_ handoff: AppIntentHandoff) throws {
        self.handoff = handoff
    }

    func load() throws -> AppIntentHandoff? {
        handoff
    }

    func clear() {
        handoff = nil
    }
}
