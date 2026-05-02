import BudgetBuddyContracts
import Foundation

nonisolated protocol CategoriesRepository: Sendable {
    func fetchFirstPage() async throws -> PaginatedCategories
}

nonisolated struct LiveCategoriesRepository: CategoriesRepository {
    private let client: AuthenticatedContractsClient
    private let errorMapper: ErrorMapper

    init(client: AuthenticatedContractsClient, errorMapper: ErrorMapper = ErrorMapper()) {
        self.client = client
        self.errorMapper = errorMapper
    }

    func fetchFirstPage() async throws -> PaginatedCategories {
        do {
            return try await CategoriesAPI.listCategories(page: 0, size: 20, apiConfiguration: client.apiConfiguration())
        } catch {
            throw errorMapper.map(error)
        }
    }
}
