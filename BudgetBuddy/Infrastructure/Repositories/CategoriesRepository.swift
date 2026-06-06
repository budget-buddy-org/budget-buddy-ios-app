import BudgetBuddyContracts
import BudgetBuddyShared
import BudgetBuddySharedUI
import Foundation
import OSLog

nonisolated protocol CategoriesRepository: Sendable {
    func fetchFirstPage() async throws -> PaginatedCategories
    func fetchPage(_ page: Int) async throws -> PaginatedCategories
    func fetchAll() async throws -> [BudgetBuddyContracts.Category]
    func get(categoryId: UUID) async throws -> BudgetBuddyContracts.Category
    func create(name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category
    func update(categoryId: UUID, name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category
    func delete(categoryId: UUID) async throws
}

nonisolated struct LiveCategoriesRepository: CategoriesRepository {
    private let client: AuthenticatedContractsClient
    private let errorMapper: ErrorMapper

    init(client: AuthenticatedContractsClient, errorMapper: ErrorMapper = ErrorMapper()) {
        self.client = client
        self.errorMapper = errorMapper
    }

    func fetchFirstPage() async throws -> PaginatedCategories {
        try await fetchPage(0)
    }

    func fetchPage(_ page: Int) async throws -> PaginatedCategories {
        Logger.core.debug("categories.fetchPage: page=\(page)")
        do {
            return try await CategoriesAPI.listCategories(page: page, size: 20, apiConfiguration: client.apiConfiguration())
        } catch {
            Logger.core.error("categories.fetchPage: error — \(error)")
            throw errorMapper.map(error)
        }
    }

    func fetchAll() async throws -> [BudgetBuddyContracts.Category] {
        Logger.core.debug("categories.fetchAll: starting")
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
                    Logger.core.debug("categories.fetchAll: fetched \(allItems.count) items")
                    return allItems
                }

                page += 1
            }
        } catch {
            Logger.core.error("categories.fetchAll: error — \(error)")
            throw errorMapper.map(error)
        }
    }

    func get(categoryId: UUID) async throws -> BudgetBuddyContracts.Category {
        do {
            return try await CategoriesAPI.getCategory(categoryId: categoryId, apiConfiguration: client.apiConfiguration())
        } catch {
            throw errorMapper.map(error)
        }
    }

    func create(name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category {
        Logger.core.debug("categories.create: name=\(name)")
        let categoryWrite = try Self.validatedWrite(name: name, monthlyBudget: monthlyBudget)
        do {
            return try await CategoriesAPI.createCategory(
                categoryWrite: categoryWrite,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            Logger.core.error("categories.create: error — \(error)")
            throw errorMapper.map(error)
        }
    }

    func update(categoryId: UUID, name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category {
        Logger.core.debug("categories.update: id=\(categoryId)")
        let categoryWrite = try Self.validatedWrite(name: name, monthlyBudget: monthlyBudget)
        do {
            return try await CategoriesAPI.updateCategory(
                categoryId: categoryId,
                categoryWrite: categoryWrite,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            Logger.core.error("categories.update: error — \(error)")
            throw errorMapper.map(error)
        }
    }

    /// Builds a schema-validated `CategoryWrite`, throwing `AppError.configuration` with a
    /// user-facing message when the input violates the contracts' generated rules.
    private static func validatedWrite(name: String, monthlyBudget: Int64?) throws -> CategoryWrite {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let error = SchemaValidation.error(for: trimmedName, against: CategoryWrite.nameRule, label: "Name") {
            throw AppError.configuration(error)
        }
        if let monthlyBudget,
           let error = SchemaValidation.error(
               for: monthlyBudget,
               against: CategoryWrite.monthlyBudgetRule,
               label: "Budget",
               format: { TransactionAmountFormatter.decimalString(fromMinorUnits: $0) }
           ) {
            throw AppError.configuration(error)
        }
        return CategoryWrite(name: trimmedName, monthlyBudget: monthlyBudget)
    }

    func delete(categoryId: UUID) async throws {
        Logger.core.debug("categories.delete: id=\(categoryId)")
        do {
            try await CategoriesAPI.deleteCategory(categoryId: categoryId, apiConfiguration: client.apiConfiguration())
        } catch {
            Logger.core.error("categories.delete: error — \(error)")
            throw errorMapper.map(error)
        }
    }
}
