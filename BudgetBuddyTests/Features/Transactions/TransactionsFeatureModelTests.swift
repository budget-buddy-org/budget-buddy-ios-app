import BudgetBuddyContracts
import BudgetBuddyShared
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

    // MARK: - Upcoming / past split

    @Test("future-dated transactions are surfaced via upcomingTransactions, soonest-first")
    func upcomingSplitsFutureDatesSoonestFirst() async {
        let today = Calendar.current.startOfDay(for: .now)
        let inTwoDays = Calendar.current.date(byAdding: .day, value: 2, to: today)!
        let inFiveDays = Calendar.current.date(byAdding: .day, value: 5, to: today)!
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!

        let sooner = makeTransaction(amount: 100, date: inTwoDays)
        let later = makeTransaction(amount: 200, date: inFiveDays)
        // Newest-first input (the list's default sort) so day grouping is contiguous.
        let items = [
            later,
            sooner,
            makeTransaction(amount: 300, date: today),
            makeTransaction(amount: 400, date: yesterday),
        ]
        let model = makeModel(transactionsRepo: FixedTransactionsRepo(items: items))

        await model.reload()

        // Soonest-first regardless of the history's newest-first ordering.
        #expect(model.upcomingTransactions.map(\.id) == [sooner.id, later.id])
        // No future day leaks into the history section.
        #expect(model.pastDays.allSatisfy { $0.id <= today })
        #expect(model.pastDays.count == 2)
    }

    @Test("multiple upcoming transactions on the same future day are ordered by time, soonest-first")
    func upcomingSortsWithinSameFutureDay() async {
        let today = Calendar.current.startOfDay(for: .now)
        let futureDay = Calendar.current.date(byAdding: .day, value: 3, to: today)!
        let morning = futureDay.addingTimeInterval(9 * 3600)
        let evening = futureDay.addingTimeInterval(18 * 3600)

        let earlier = makeTransaction(amount: 100, date: morning)
        let later = makeTransaction(amount: 200, date: evening)
        // Newest-first input (the list's default sort) so the same-day bucket is contiguous.
        let items = [later, earlier, makeTransaction(amount: 300, date: today)]
        let model = makeModel(transactionsRepo: FixedTransactionsRepo(items: items))

        await model.reload()

        // Both land in a single future-day group, then flatten soonest-first by time.
        #expect(model.upcomingTransactions.map(\.id) == [earlier.id, later.id])
    }

    @Test("upcomingTransactions is empty and pastDays covers everything when nothing is future-dated")
    func upcomingEmptyWhenNoFutureDates() async {
        let today = Calendar.current.startOfDay(for: .now)
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!
        let items = [
            makeTransaction(amount: 100, date: today),
            makeTransaction(amount: 200, date: yesterday),
        ]
        let model = makeModel(transactionsRepo: FixedTransactionsRepo(items: items))

        await model.reload()

        #expect(model.upcomingTransactions.isEmpty)
        #expect(model.pastDays.count == model.groupedTransactions.count)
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

    @Test("confirmDelete restores the snapshot and surfaces the error via viewState when delete fails")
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
        // The delete is triggered from the list, where the editor sheet is not mounted, so the
        // failure must surface via `viewState` (the inline list banner) rather than the orphaned
        // `editorErrorMessage`. See issue #83.
        #expect(
            model.viewState == .error(.transport("Simulated delete failure")),
            "A failed list-triggered delete should set viewState to .error so the inline banner renders"
        )
    }

    @Test("confirmDelete on the last remaining transaction surfaces .error, not .loading or .empty")
    func deleteLastItemRollbackOnFailure() async {
        let sole = makeTransaction(amount: 100, date: .now)
        let model = makeModel(transactionsRepo: FailOnDeleteRepo(items: [sole]))

        await model.reload()

        await model.confirmDelete(transactionID: sole.id)

        // Optimistically removing the only row empties the list (viewState → .loading); the
        // restored snapshot must bring it back and land on .error so the inline banner — not
        // the empty/loading state — renders.
        #expect(model.transactions.count == 1, "The sole transaction should be restored after a failed delete")
        #expect(model.groupedTransactions.count == 1)
        #expect(model.viewState == .error(.transport("Simulated delete failure")))
    }

    @Test("deleting a day's only transaction drops that day group and keeps the other day (issue #73)")
    func deleteRemovesEmptyDayGroup() async {
        let today = Calendar.current.startOfDay(for: .now)
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!

        let soleTodayTxn = makeTransaction(amount: 1200, date: today)
        let items = [
            soleTodayTxn,
            makeTransaction(amount: 450, date: yesterday),
            makeTransaction(amount: 100_000, date: yesterday),
        ]
        let model = makeModel(transactionsRepo: MutableTransactionsRepo(items: items))

        await model.reload()
        #expect(model.groupedTransactions.count == 2)

        await model.confirmDelete(transactionID: soleTodayTxn.id)

        // The "today" group must disappear entirely once its only transaction is gone — a
        // lingering group is what surfaced as the stale ghost header in the UI.
        #expect(model.groupedTransactions.count == 1)
        #expect(model.groupedTransactions.contains { $0.id == today } == false)
        #expect(model.groupedTransactions.first?.id == yesterday)
        #expect(model.groupedTransactions.first?.transactions.count == 2)
    }

    // MARK: - Filter chips & active state

    @Test("no chips and hasActiveFilters is false when no filters are active")
    func chipsEmptyByDefault() {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        #expect(model.activeFilterChips.isEmpty)
        #expect(model.hasActiveFilters == false)
    }

    @Test("the search query does not produce a filter chip (it belongs to the search field)")
    func queryDoesNotProduceChip() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.query = "groceries"
        await model.applyFilters()

        #expect(model.activeFilterChips.isEmpty)
        #expect(model.hasActiveFilters == false)
    }

    @Test("a type filter produces a capitalized type chip and marks filters active")
    func typeChip() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.type = .expense
        await model.applyFilters()

        #expect(model.hasActiveFilters == true)
        #expect(model.activeFilterChips.contains { $0.kind == .type && $0.label.lowercased() == "expense" })
    }

    @Test("ascending sort produces an 'Oldest first' chip; descending (default) produces none")
    func sortChip() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.sort = .asc
        await model.applyFilters()
        #expect(model.activeFilterChips.contains { $0.kind == .sort && $0.label == "Oldest first" })

        model.draftFilters.sort = .desc
        await model.applyFilters()
        #expect(model.activeFilterChips.contains { $0.kind == .sort } == false)
    }

    @Test("a start or end date produces a single 'Date range' chip")
    func dateRangeChip() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.start = .now
        await model.applyFilters()

        #expect(model.activeFilterChips.filter { $0.kind == .dateRange }.count == 1)
    }

    @Test("removeFilter clears only the targeted dimension")
    func removeFilterClearsOneDimension() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.type = .expense
        model.draftFilters.sort = .asc
        await model.applyFilters()

        await model.removeFilter(.type)

        #expect(model.activeFilters.type == nil)
        #expect(model.activeFilters.sort == .asc, "sort should remain after removing only the type")
    }

    @Test("removeFilter(.dateRange) clears both start and end")
    func removeFilterClearsDateRange() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.start = .now
        model.draftFilters.end = .now
        await model.applyFilters()

        await model.removeFilter(.dateRange)

        #expect(model.activeFilters.start == nil)
        #expect(model.activeFilters.end == nil)
    }

    @Test("clearAllFilters clears every dimension but preserves the search query")
    func clearAllPreservesQuery() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        model.draftFilters.query = "rent"
        model.draftFilters.type = .expense
        model.draftFilters.start = .now
        model.draftFilters.sort = .asc
        await model.applyFilters()

        await model.clearAllFilters()

        #expect(model.hasActiveFilters == false)
        #expect(model.activeFilterChips.isEmpty)
        #expect(model.activeFilters.query == "rent", "the search query should survive Clear All")
    }

    // MARK: - Search session

    @Test("clearSearch clears the active query synchronously")
    func clearSearchResetsState() async {
        let model = makeModel(transactionsRepo: FixedTransactionsRepo(items: Transaction.previewList))
        model.draftFilters.query = "groceries"
        await model.applyFilters()
        #expect(model.activeFilters.query == "groceries")

        // clearSearch resets the query immediately and reloads the recent-transactions list
        // in the background (so the blank-query search surface shows recent items). Only the
        // synchronous query reset is asserted here; the recent-list reload is covered by the
        // search UI tests.
        model.clearSearch()

        #expect(model.activeFilters.query == nil)
        #expect(model.draftFilters.query == nil)
    }

    @Test("presentCreate applies prefill values onto the default draft")
    func presentCreateAppliesPrefill() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let categoryId = UUID()

        await model.presentCreate(prefill: AddTransactionPrefill(
            categoryId: categoryId,
            amountMinorUnits: 4321,
            type: .income,
            currency: "eur",
            date: date,
            note: "Salary"
        ))

        #expect(model.editorMode == .create)
        #expect(model.editorDraft.categoryId == categoryId)
        #expect(model.editorDraft.amountMinorUnits == 4321)
        #expect(model.editorDraft.type == .income)
        #expect(model.editorDraft.currency == "EUR")
        #expect(model.editorDraft.date == date)
        #expect(model.editorDraft.description == "Salary")
    }

    @Test("presentCreate preserves existing defaults when prefill omits values")
    func presentCreatePreservesDefaults() async {
        let model = makeModel(transactionsRepo: EmptyTransactionsRepo())

        await model.presentCreate(prefill: AddTransactionPrefill(note: "  "))

        #expect(model.editorDraft.categoryId == nil)
        #expect(model.editorDraft.amountMinorUnits == nil)
        #expect(model.editorDraft.type == .expense)
        #expect(!model.editorDraft.currency.isEmpty)
        #expect(model.editorDraft.description.isEmpty)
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
