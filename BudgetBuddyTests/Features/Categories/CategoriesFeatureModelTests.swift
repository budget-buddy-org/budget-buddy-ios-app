import BudgetBuddyContracts
import Foundation
import Testing
@testable import BudgetBuddy

@Suite("CategoriesFeatureModel")
@MainActor
struct CategoriesFeatureModelTests {

    // MARK: - Delete with snapshot rollback

    @Test("confirmDelete restores the snapshot and surfaces the error via viewState when delete fails")
    func deleteRollbackOnFailure() async {
        let categories = [
            Category(id: UUID(), name: "Groceries"),
            Category(id: UUID(), name: "Rent"),
        ]
        let targetId = categories[0].id
        let model = CategoriesFeatureModel(
            repository: FailOnDeleteCategoriesRepo(categories: categories),
            transactionsRepository: FixedTransactionsRepository(transactions: [])
        )

        await model.reload()
        let countBefore = model.categories.count

        model.requestDelete(categoryId: targetId)
        await model.confirmDelete()

        #expect(model.categories.count == countBefore, "Snapshot should be restored after a failed delete")
        // The delete is triggered from the list, where the editor sheet is not mounted, so the
        // failure must surface via `viewState` (the inline list banner) rather than the orphaned
        // `editorErrorMessage`. See issue #83.
        #expect(
            model.viewState == .error(.transport("Simulated delete failure")),
            "A failed list-triggered delete should set viewState to .error so the inline banner renders"
        )
    }
}

/// Returns categories on reads but throws on `delete()`.
private struct FailOnDeleteCategoriesRepo: CategoriesRepository {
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
