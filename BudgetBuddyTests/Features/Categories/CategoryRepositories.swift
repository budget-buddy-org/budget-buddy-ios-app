import BudgetBuddyContracts
import Foundation
@testable import BudgetBuddy

/// Returns categories on reads but throws on `delete()`. Mirrors `FailOnDeleteRepo` for
/// transactions so categories delete-failure tests share a single reusable stub.
struct FailOnDeleteCategoriesRepo: CategoriesRepository {
    let categories: [BudgetBuddyContracts.Category]

    func fetchFirstPage() async throws -> PaginatedCategories {
        PaginatedCategories(items: categories, meta: PaginationMeta(page: 0, size: 20, total: Int64(categories.count)))
    }
    func fetchPage(_ page: Int) async throws -> PaginatedCategories {
        PaginatedCategories(items: categories, meta: PaginationMeta(page: page, size: 20, total: Int64(categories.count)))
    }
    func fetchAll() async throws -> [BudgetBuddyContracts.Category] { categories }
    func get(categoryId: UUID) async throws -> BudgetBuddyContracts.Category {
        guard let match = categories.first(where: { $0.id == categoryId }) else {
            throw AppError.transport("not found")
        }
        return match
    }
    func create(name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category {
        BudgetBuddyContracts.Category(id: UUID(), name: name, monthlyBudget: monthlyBudget)
    }
    func update(categoryId: UUID, name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category {
        BudgetBuddyContracts.Category(id: categoryId, name: name, monthlyBudget: monthlyBudget)
    }
    func delete(categoryId: UUID) async throws { throw AppError.transport("Simulated delete failure") }
}
