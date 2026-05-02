import BudgetBuddyContracts
import Foundation

nonisolated protocol CategoriesRepository: Sendable {
    func fetchFirstPage() async throws -> PaginatedCategories
    func fetchAll() async throws -> [BudgetBuddyContracts.Category]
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

    func fetchAll() async throws -> [BudgetBuddyContracts.Category] {
        do {
            var page = 0
            var allItems: [BudgetBuddyContracts.Category] = []

            while true {
                let response = try await CategoriesAPI.listCategories(
                    page: page,
                    size: 50,
                    apiConfiguration: client.apiConfiguration()
                )
                allItems.append(contentsOf: response.items)

                if Int64(allItems.count) >= response.meta.total || response.items.isEmpty {
                    return allItems
                }

                page += 1
            }
        } catch {
            throw errorMapper.map(error)
        }
    }
}
