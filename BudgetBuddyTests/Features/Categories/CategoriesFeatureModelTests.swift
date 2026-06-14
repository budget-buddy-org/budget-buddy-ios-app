import BudgetBuddyContracts
import Foundation
import Testing
@testable import BudgetBuddy

@Suite("CategoriesFeatureModel")
@MainActor
struct CategoriesFeatureModelTests {

    // MARK: - Delete with snapshot rollback

    @Test("confirmDelete restores the snapshot and surfaces the error via an action alert when delete fails")
    func deleteRollbackOnFailure() async {
        let categories = [
            Category(id: UUID(), name: "Groceries"),
            Category(id: UUID(), name: "Rent"),
        ]
        let targetId = categories[0].id
        let model = CategoriesFeatureModel(
            store: CategoryStore(repository: FailOnDeleteCategoriesRepo(categories: categories)),
            transactionsRepository: FixedTransactionsRepository(transactions: [])
        )

        await model.reload()
        let countBefore = model.categories.count

        model.requestDelete(categoryId: targetId)
        await model.confirmDelete(categoryId: targetId)

        #expect(model.categories.count == countBefore, "Snapshot should be restored after a failed delete")
        // A failed list-triggered delete is a discrete action — it surfaces via `actionErrorMessage`
        // (a native alert), while the restored list stays loaded rather than flipping the whole
        // screen to an error.
        #expect(model.actionErrorMessage == "Simulated delete failure")
        #expect(model.viewState == .loaded)
    }

    @Test("confirmDelete on the last remaining category restores .loaded and alerts, not .loading or .empty")
    func deleteLastItemRollbackOnFailure() async {
        let sole = Category(id: UUID(), name: "Groceries")
        let model = CategoriesFeatureModel(
            store: CategoryStore(repository: FailOnDeleteCategoriesRepo(categories: [sole])),
            transactionsRepository: FixedTransactionsRepository(transactions: [])
        )

        await model.reload()

        model.requestDelete(categoryId: sole.id)
        await model.confirmDelete(categoryId: sole.id)

        // Optimistically removing the only row empties the list (viewState → .loading); the
        // restored snapshot must bring it back to .loaded and surface the failure as an action
        // alert — not leave the empty/loading state on screen.
        #expect(model.categories.count == 1, "The sole category should be restored after a failed delete")
        #expect(model.viewState == .loaded)
        #expect(model.actionErrorMessage == "Simulated delete failure")
    }
}
