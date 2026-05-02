import BudgetBuddyContracts
import Foundation

nonisolated protocol TransactionsRepository: Sendable {
    func fetchFirstPage() async throws -> PaginatedTransactions
}

nonisolated struct LiveTransactionsRepository: TransactionsRepository {
    private let client: AuthenticatedContractsClient
    private let errorMapper: ErrorMapper

    init(client: AuthenticatedContractsClient, errorMapper: ErrorMapper = ErrorMapper()) {
        self.client = client
        self.errorMapper = errorMapper
    }

    func fetchFirstPage() async throws -> PaginatedTransactions {
        do {
            return try await TransactionsAPI.listTransactions(page: 0, size: 20, sort: .desc, apiConfiguration: client.apiConfiguration())
        } catch {
            throw errorMapper.map(error)
        }
    }
}
