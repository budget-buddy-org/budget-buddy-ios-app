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
        await model.confirmDelete(categoryId: targetId)

        #expect(model.categories.count == countBefore, "Snapshot should be restored after a failed delete")
        // The delete is triggered from the list, where the editor sheet is not mounted, so the
        // failure must surface via `viewState` (the inline list banner) rather than the orphaned
        // `editorErrorMessage`. See issue #83.
        #expect(
            model.viewState == .error(.transport("Simulated delete failure")),
            "A failed list-triggered delete should set viewState to .error so the inline banner renders"
        )
    }

    @Test("confirmDelete on the last remaining category surfaces .error, not .loading or .empty")
    func deleteLastItemRollbackOnFailure() async {
        let sole = Category(id: UUID(), name: "Groceries")
        let model = CategoriesFeatureModel(
            repository: FailOnDeleteCategoriesRepo(categories: [sole]),
            transactionsRepository: FixedTransactionsRepository(transactions: [])
        )

        await model.reload()

        model.requestDelete(categoryId: sole.id)
        await model.confirmDelete(categoryId: sole.id)

        // Optimistically removing the only row empties the list (viewState → .loading); the
        // restored snapshot must bring it back and land on .error so the inline banner — not
        // the empty/loading state — renders.
        #expect(model.categories.count == 1, "The sole category should be restored after a failed delete")
        #expect(model.viewState == .error(.transport("Simulated delete failure")))
    }
}
