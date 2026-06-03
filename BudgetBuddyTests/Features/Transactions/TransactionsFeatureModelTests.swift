import BudgetBuddyContracts
import Foundation
import Testing
@testable import BudgetBuddy

@MainActor
@Suite("TransactionsFeatureModel")
struct TransactionsFeatureModelTests {

    // MARK: - Initial state

    @Test("initial viewState is idle before any load")
    func initialStateIsIdle() {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        #expect(model.viewState == .idle)
        #expect(model.transactions.isEmpty)
        #expect(model.groupedTransactions.isEmpty)
    }

    // MARK: - Load / reload

    @Test("reload transitions to .empty when the repository returns no items")
    func reloadEmptyResponse() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        await model.reload()
        #expect(model.viewState == .empty)
        #expect(model.transactions.isEmpty)
        #expect(model.groupedTransactions.isEmpty)
    }

    @Test("reload transitions to .loaded when the repository returns transactions")
    func reloadWithTransactions() async {
        let model = makeModel(transactionsRepo: FixedTransactionsRepo(items: Transaction.previewList))
        await model.reload()
        #expect(model.viewState == .loaded)
        #expect(!model.transactions.isEmpty)
    }

    @Test("reload transitions to .error when the repository throws")
    func reloadError() async {
        let model = makeModel(transactionsRepo: AlwaysFailingTransactionsRepo())
        await model.reload()
        if case .error = model.viewState { /* expected */ } else {
            #expect(Bool(false), "Expected .error viewState after a repository failure")
        }
    }

    @Test("repeated reload replaces previous transactions instead of appending")
    func reloadReplacesData() async {
        let repo = ToggleTransactionsRepo(firstItems: Transaction.previewList, laterItems: [Transaction.previewList[0]])
        let model = makeModel(transactionsRepo: repo)

        await model.reload()
        let countAfterFirst = model.transactions.count

        await model.reload()
        #expect(model.transactions.count < countAfterFirst)
    }

    // MARK: - Grouping

    @Test("transactions on the same calendar day are grouped into one TransactionDay")
    func groupingByDay() async {
        let today = Calendar.current.startOfDay(for: .now)
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!

        let txns = [
            makeTransaction(amount: 100, date: today),
            makeTransaction(amount: 200, date: today),
            makeTransaction(amount: 300, date: yesterday),
        ]
        let model = makeModel(transactionsRepo: FixedTransactionsRepo(items: txns))

        await model.reload()

        #expect(model.groupedTransactions.count == 2)
        let todayGroup = model.groupedTransactions.first { $0.id == today }
        #expect(todayGroup?.transactions.count == 2)
    }

    @Test("each TransactionDay.id equals the start of that calendar day")
    func groupDayIdIsStartOfDay() async {
        let today = Calendar.current.startOfDay(for: .now)
        let txns = [makeTransaction(amount: 100, date: today.addingTimeInterval(3600))]
        let model = makeModel(transactionsRepo: FixedTransactionsRepo(items: txns))

        await model.reload()

        #expect(model.groupedTransactions.first?.id == today)
    }

    // MARK: - canLoadMore

    @Test("canLoadMore is false when pageMeta is nil (before first load)")
    func canLoadMoreBeforeLoad() {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        #expect(model.canLoadMore == false)
    }

    @Test("canLoadMore is false when the page meta indicates all items are loaded")
    func canLoadMoreExhausted() async {
        let items = Transaction.previewList
        let model = makeModel(transactionsRepo: FixedTransactionsRepo(items: items))
        await model.reload()
        #expect(model.canLoadMore == false)
    }

    @Test("canLoadMore is true when the page meta indicates more pages exist")
    func canLoadMoreHasMore() async {
        let model = makeModel(transactionsRepo: SinglePageWithMoreRepo())
        await model.reload()
        #expect(model.canLoadMore == true)
    }

    // MARK: - Delete with snapshot rollback

    @Test("confirmDelete restores the snapshot and sets editorErrorMessage when delete fails")
    func deleteRollbackOnFailure() async {
        let items = [
            makeTransaction(amount: 100, date: .now),
            makeTransaction(amount: 200, date: .now),
        ]
        let targetId = items[0].id
        let model = makeModel(transactionsRepo: FailOnDeleteRepo(items: items))

        await model.reload()
        let countBefore = model.transactions.count

        await model.confirmDelete(transactionID: targetId)

        #expect(model.transactions.count == countBefore, "Snapshot should be restored after a failed delete")
        #expect(model.editorErrorMessage != nil, "An error message should be set after a failed delete")
    }

    // MARK: - Filter summary

    @Test("activeFilterSummary is nil when no filters are active")
    func filterSummaryNilByDefault() {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        #expect(model.activeFilterSummary == nil)
    }

    @Test("activeFilterSummary includes the search query in quotes")
    func filterSummaryWithQuery() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.query = "groceries"
        await model.applyFilters()

        let summary = model.activeFilterSummary
        #expect(summary?.contains("\"groceries\"") == true)
    }

    @Test("activeFilterSummary includes the transaction type capitalized")
    func filterSummaryWithType() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.type = .expense
        await model.applyFilters()

        #expect(model.activeFilterSummary?.lowercased().contains("expense") == true)
    }

    @Test("activeFilterSummary includes 'Oldest first' for ascending sort order")
    func filterSummaryAscendingSort() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.sort = .asc
        await model.applyFilters()

        #expect(model.activeFilterSummary?.contains("Oldest first") == true)
    }

    @Test("activeFilterSummary does not mention sort order for descending (default) sort")
    func filterSummaryDescendingSortNotMentioned() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.sort = .desc
        await model.applyFilters()

        #expect(model.activeFilterSummary?.contains("Oldest first") != true)
    }

    @Test("activeFilterSummary includes 'Date range' when start or end date is set")
    func filterSummaryWithDateRange() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.start = .now
        await model.applyFilters()

        #expect(model.activeFilterSummary?.contains("Date range") == true)
    }

    @Test("activeFilterSummary combines multiple active filters with ' · ' separator")
    func filterSummaryCombinesMultipleFilters() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.query = "rent"
        model.draftFilters.type = .expense
        await model.applyFilters()

        #expect(model.activeFilterSummary?.contains(" · ") == true)
    }

    // MARK: - Helpers

    private func makeModel(transactionsRepo: some TransactionsRepository) -> TransactionsFeatureModel {
        TransactionsFeatureModel(
            transactionsRepository: transactionsRepo,
            categoriesRepository: EmptyCategoriesRepo()
        )
    }

    private func makeTransaction(amount: Int64, date: Date) -> Transaction {
        Transaction(id: UUID(), categoryId: UUID(), amount: amount, type: .expense, currency: "USD", date: date)
    }
}
