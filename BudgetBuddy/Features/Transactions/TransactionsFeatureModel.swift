import BudgetBuddyContracts
import BudgetBuddyShared
import FactoryKit
import Foundation
import Observation
import OSLog
import BudgetBuddySharedUI

@MainActor
@Observable
final class TransactionsFeatureModel {
    enum ViewState: Equatable {
        case idle
        case loading
        case loaded
        case empty
        case error(AppError)
    }

    enum EditorMode: Equatable, Identifiable {
        case create
        case edit(UUID)

        var id: String {
            switch self {
            case .create:
                "create"
            case .edit(let id):
                "edit-\(id.uuidString)"
            }
        }
    }

    enum Sheet: Identifiable {
        case filters
        case editor(EditorMode)

        var id: String {
            switch self {
            case .filters:
                "filters"
            case .editor(let mode):
                "editor-\(mode.id)"
            }
        }
    }

    struct Filters: Equatable, Sendable {
        var query: String?
        var categoryId: UUID?
        var start: Date?
        var end: Date?
        var type: TransactionType?
        var sort: TransactionsAPI.Sort_listTransactions = .desc

        static let empty = Filters()

        var isEmpty: Bool { self == .empty }

        /// Whether any *non-search* dimension is active (category, date, type, or a
        /// non-default sort). `query` is excluded because it is surfaced by the search
        /// field, not by the filter chips/badge.
        var hasActiveFilters: Bool {
            categoryId != nil || start != nil || end != nil || type != nil || sort != .desc
        }
    }

    /// A single removable active-filter chip rendered on the list. `query` is intentionally
    /// not represented here — it belongs to the search field.
    struct FilterChip: Identifiable, Equatable {
        enum Kind: Hashable {
            case category
            case dateRange
            case type
            case sort
        }

        let kind: Kind
        let label: String

        var id: Kind { kind }
    }

    /// A single calendar day's worth of transactions, used to render the list in
    /// date-grouped sections with a per-day total.
    struct TransactionDay: Identifiable {
        /// Start of the day — stable, unique identity for `ForEach`.
        let id: Date
        let transactions: [BudgetBuddyContracts.Transaction]

        /// Net change for the day in minor units (income positive, expense negative).
        var net: Int64 {
            transactions.reduce(0) { $0 + ($1.type == .income ? $1.amount : -$1.amount) }
        }

        /// The shared currency for the day, or `nil` when the day mixes currencies
        /// (in which case a single net total would be meaningless).
        var currency: String? {
            let currencies = Set(transactions.map(\.currency))
            return currencies.count == 1 ? currencies.first : nil
        }
    }

    private let transactionsRepository: TransactionsRepository
    private let categoryStore: CategoryStore
    private let userPreferencesStore: UserPreferencesStore

    private(set) var transactions: [BudgetBuddyContracts.Transaction] = []

    /// Transactions grouped into per-day sections, newest day first. The list request is
    /// capped at end-of-tomorrow (see `listRequestQuery`), so the newest group is at most
    /// tomorrow — the view simply labels that day's header "Tomorrow". No separate
    /// future/past split is needed: anything dated beyond tomorrow never reaches the client.
    private(set) var groupedTransactions: [TransactionDay] = []

    /// The category collection backing the editor's picker, read straight from the shared
    /// `CategoryStore` so categories created/edited on the Categories tab appear here, and a
    /// category created inline here appears on that tab — without either screen going stale.
    var categories: [BudgetBuddyContracts.Category] { categoryStore.categories }
    private(set) var viewState: ViewState = .idle
    private(set) var isRefreshing = false
    private(set) var isLoadingMore = false
    private(set) var isSaving = false
    private(set) var isSavingCategory = false
    private(set) var editorErrorMessage: String?
    private(set) var categoriesErrorMessage: String?
    private(set) var categoryCreationErrorMessage: String?
    var newCategoryName: String = ""
    private(set) var pageMeta: PaginationMeta?
    private(set) var activeFilters: Filters = .empty
    var draftFilters: Filters = .empty
    private(set) var presentedSheet: Sheet?
    private(set) var deleteConfirmationID: UUID?
    /// A discrete action the user just triggered (delete a row, open the editor) failed.
    /// Surfaced as a native alert — see `errorAlert`. Distinct from `transientErrorMessage`
    /// (background refresh failures shown as a toast) and inline field validation.
    private(set) var actionErrorMessage: String?
    /// A background refresh/pagination failed while existing data is still on screen. Surfaced
    /// as a non-blocking toast — see `errorToast` — so a transient hiccup degrades gracefully.
    private(set) var transientErrorMessage: String?
    var editorDraft = TransactionDraft()
    /// Snapshot of the draft as the editor was opened, used to detect unsaved edits
    /// (see `hasEditorChanges`). Captured in `presentCreate`/`presentEdit`.
    private(set) var originalEditorDraft = TransactionDraft()
    private(set) var editorMode: EditorMode = .create

    init(
        transactionsRepository: TransactionsRepository? = nil,
        categoryStore: CategoryStore? = nil,
        userPreferencesStore: UserPreferencesStore? = nil
    ) {
        self.transactionsRepository = transactionsRepository ?? Container.shared.transactionsRepository()
        self.categoryStore = categoryStore ?? Container.shared.categoryStore()
        self.userPreferencesStore = userPreferencesStore ?? Container.shared.userPreferencesStore()
    }

    var canLoadMore: Bool {
        guard let pageMeta else { return false }
        return Int64(transactions.count) < pageMeta.total
    }

    /// Whether any filter chip is active (drives the toolbar badge and chip-row visibility).
    /// Excludes the search `query`, which is surfaced by the search field instead.
    var hasActiveFilters: Bool { activeFilters.hasActiveFilters }

    /// The active filters rendered as removable chips on the list. Order is stable
    /// (category → date → type → sort) so chips don't reshuffle as the user edits them.
    var activeFilterChips: [FilterChip] {
        var chips: [FilterChip] = []
        if let categoryId {
            // Fall back to a generic label if the category name can't be resolved yet (e.g.
            // categories failed to load): the chip must stay visible so a category filter is
            // always removable, matching the toolbar badge driven by `hasActiveFilters`.
            let name = categories.first(where: { $0.id == categoryId })?.name ?? "Category"
            chips.append(FilterChip(kind: .category, label: name))
        }
        if startDate != nil || endDate != nil {
            chips.append(FilterChip(kind: .dateRange, label: "Date range"))
        }
        if let type = activeFilters.type {
            chips.append(FilterChip(kind: .type, label: type.rawValue.capitalized))
        }
        if activeFilters.sort == .asc {
            chips.append(FilterChip(kind: .sort, label: "Oldest first"))
        }
        return chips
    }

    private var categoryId: UUID? { activeFilters.categoryId }
    private var startDate: Date? { activeFilters.start }
    private var endDate: Date? { activeFilters.end }

    /// Whether the current editor draft satisfies the schema rules and can be submitted.
    /// Drives the Save button's enabled state so invalid input never reaches the network.
    var canSaveTransaction: Bool { editorDraft.validationError == nil }

    /// Whether the draft differs from the values the editor opened with. Drives the Save
    /// button so an unchanged transaction can't be re-submitted.
    var hasEditorChanges: Bool { editorDraft != originalEditorDraft }

    func loadIfNeeded() async {
        guard viewState == .idle else {
            Logger.ui.debug("transactions: loadIfNeeded skipped, state=\(String(describing: self.viewState))")
            return
        }
        await loadCategoriesIfNeeded()
        await reload()
    }

    func reload() async {
        Logger.ui.debug("transactions: reload page=0")
        viewState = .loading
        do {
            let page = try await transactionsRepository.list(query: listRequestQuery(page: 0))
            applyReload(page)
            Logger.ui.debug("transactions: loaded \(page.items.count) items")
        } catch {
            Logger.ui.error("transactions: reload error — \(error)")
            transactions.removeAll()
            pageMeta = nil
            viewState = .error(.from(error))
        }
    }

    func refresh() async {
        isRefreshing = true
        defer { isRefreshing = false }
        await reload()
    }

    func loadMore() async {
        guard canLoadMore, !isLoadingMore, let pageMeta else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            let nextPage = pageMeta.page + 1
            Logger.ui.debug("transactions: loadMore page=\(nextPage)")
            let page = try await transactionsRepository.list(query: listRequestQuery(page: nextPage))
            transactions.append(contentsOf: page.items)
            self.pageMeta = page.meta
            rebuildGroupedTransactions()
        } catch {
            Logger.ui.error("transactions: loadMore error — \(error)")
            // Existing pages are still valid — surface the failure as a transient toast rather
            // than replacing the list, and leave the loaded content untouched.
            if case .loaded = viewState {
                transientErrorMessage = AppError.from(error).localizedDescription
            }
        }
    }

    func presentFilters() {
        draftFilters = activeFilters
        presentedSheet = .filters
    }

    func applyFilters() async {
        Logger.ui.debug("transactions: applyFilters")
        activeFilters = draftFilters
        presentedSheet = nil
        await reload()
    }

    func resetDraftFilters() {
        draftFilters = .empty
    }

    /// Removes a single active-filter dimension directly from the list (chip `x`) and
    /// reloads immediately — no separate Apply step. The search `query` is preserved.
    func removeFilter(_ kind: FilterChip.Kind) async {
        Logger.ui.debug("transactions: removeFilter \(String(describing: kind))")
        switch kind {
        case .category:
            activeFilters.categoryId = nil
        case .dateRange:
            activeFilters.start = nil
            activeFilters.end = nil
        case .type:
            activeFilters.type = nil
        case .sort:
            activeFilters.sort = .desc
        }
        draftFilters = activeFilters
        await reload()
    }

    /// Clears every filter dimension in one step (Clear All) and reloads immediately.
    /// Preserves the search `query`, which is owned by the search field.
    func clearAllFilters() async {
        Logger.ui.debug("transactions: clearAllFilters")
        let query = activeFilters.query
        activeFilters = Filters(query: query)
        draftFilters = activeFilters
        await reload()
    }

    func presentCreate(prefill: AddTransactionPrefill? = nil) async {
        await loadCategoriesIfNeeded()
        editorMode = .create
        editorDraft = TransactionDraft(
            categoryId: prefill?.categoryId,
            amountMinorUnits: prefill?.amountMinorUnits,
            type: prefill?.type.map { transactionType(from: $0) } ?? .expense,
            currency: prefill?.normalizedCurrency(defaultCurrencyCode: defaultCurrencyCode) ?? defaultCurrencyCode,
            date: prefill?.date ?? .now,
            description: prefill?.normalizedNote ?? ""
        )
        originalEditorDraft = editorDraft
        editorErrorMessage = nil
        presentedSheet = .editor(.create)
        revalidateCategoriesInBackground()
    }

    func presentEdit(transactionID: UUID) async {
        await loadCategoriesIfNeeded()
        editorMode = .edit(transactionID)
        editorErrorMessage = nil
        isSaving = true

        do {
            let transaction = try await transactionsRepository.get(transactionID: transactionID)
            editorDraft = TransactionDraft(transaction: transaction)
            originalEditorDraft = editorDraft
            presentedSheet = .editor(.edit(transactionID))
            revalidateCategoriesInBackground()
        } catch {
            // Opening the editor is a discrete action — report it via an alert and leave the
            // list as-is, rather than replacing the whole screen with an error state.
            actionErrorMessage = AppError.from(error).localizedDescription
        }

        isSaving = false
    }

    func dismissSheet() {
        presentedSheet = nil
        editorErrorMessage = nil
    }

    func createCategory() async {
        let name = newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines)
        if let error = SchemaValidation.error(for: name, against: CategoryWrite.nameRule, label: "Name") {
            categoryCreationErrorMessage = error
            return
        }
        isSavingCategory = true
        categoryCreationErrorMessage = nil
        defer { isSavingCategory = false }
        do {
            // Create through the shared store so the new category is immediately visible on the
            // Categories tab as well, then select it in the draft.
            let created = try await categoryStore.create(name: name, monthlyBudget: nil)
            editorDraft.categoryId = created.id
            newCategoryName = ""
        } catch {
            categoryCreationErrorMessage = error.localizedDescription
        }
    }

    func requestDelete(transactionID: UUID) {
        deleteConfirmationID = transactionID
    }

    func cancelDelete() {
        deleteConfirmationID = nil
    }

    func confirmDelete(transactionID: UUID) async {
        Logger.ui.debug("transactions: confirmDelete id=\(transactionID)")
        let snapshot = transactions
        transactions.removeAll { $0.id == transactionID }
        rebuildGroupedTransactions()
        if transactions.isEmpty {
            viewState = .loading
        }

        do {
            try await transactionsRepository.delete(transactionID: transactionID)
            await reloadAfterMutation()
        } catch {
            Logger.ui.error("transactions: delete error — \(error)")
            transactions = snapshot
            rebuildGroupedTransactions()
            // Restore the loaded list (the optimistic removal may have flipped us to .loading
            // when it emptied the list) and report the failed delete as a discrete-action alert.
            viewState = .loaded
            actionErrorMessage = AppError.from(error).localizedDescription
        }
    }

    func dismissActionError() {
        actionErrorMessage = nil
    }

    func dismissTransientError() {
        transientErrorMessage = nil
    }

    /// Clears the editor's save-failure message (surfaced as an alert over the editor sheet).
    func dismissEditorError() {
        editorErrorMessage = nil
    }

    func saveEditor() async {
        isSaving = true
        editorErrorMessage = nil
        defer { isSaving = false }

        do {
            switch editorMode {
            case .create:
                Logger.ui.debug("transactions: saveEditor create")
                _ = try await transactionsRepository.create(draft: editorDraft)
            case .edit(let transactionID):
                Logger.ui.debug("transactions: saveEditor edit id=\(transactionID)")
                _ = try await transactionsRepository.update(transactionID: transactionID, draft: editorDraft)
            }
            Logger.ui.info("transactions: saved successfully")
            presentedSheet = nil
            await reloadAfterMutation()
        } catch {
            Logger.ui.error("transactions: save error — \(error)")
            editorErrorMessage = error.localizedDescription
        }
    }

    func showTransactions(with filters: Filters) async {
        await loadCategoriesIfNeeded()
        activeFilters = filters
        draftFilters = filters
        await reload()
    }

    func categoryName(for transaction: BudgetBuddyContracts.Transaction) -> String? {
        categories.first(where: { $0.id == transaction.categoryId })?.name
    }

    private func loadCategoriesIfNeeded() async {
        do {
            try await categoryStore.loadIfNeeded()
            categoriesErrorMessage = nil
        } catch {
            categoriesErrorMessage = AppError.from(error).localizedDescription
        }
    }

    /// Re-fetches the category list through the shared store. The editor's picker must reflect
    /// categories created or renamed on the Categories tab since this model last loaded, so
    /// opening the editor revalidates in the background rather than trusting a stale cache.
    private func refreshCategories() async {
        do {
            try await categoryStore.reload()
            categoriesErrorMessage = nil
        } catch {
            // Keep the existing picker contents on a refresh failure; surface the notice inline.
            categoriesErrorMessage = AppError.from(error).localizedDescription
        }
    }

    /// Revalidates categories without blocking editor presentation: the sheet opens immediately
    /// with whatever's cached (guaranteed non-empty by `loadCategoriesIfNeeded`), then the fresh
    /// list lands a moment later.
    private func revalidateCategoriesInBackground() {
        Task { await refreshCategories() }
    }

    private func reloadAfterMutation() async {
        let invalidated = transactionsRepository.invalidatedQuery(from: currentQuery(page: 0))
        activeFilters = Filters(
            query: invalidated.query,
            categoryId: invalidated.categoryId,
            start: invalidated.start,
            end: invalidated.end,
            type: invalidated.type,
            sort: invalidated.sort
        )
        draftFilters = activeFilters
        await reload()
    }

    private func applyReload(_ page: PaginatedTransactions) {
        transactions = page.items
        pageMeta = page.meta
        rebuildGroupedTransactions()
        if page.items.isEmpty {
            viewState = .empty
        } else {
            viewState = .loaded
        }
    }

    private func rebuildGroupedTransactions() {
        let calendar = Calendar.current
        var days: [TransactionDay] = []
        var currentDay: Date?
        var bucket: [BudgetBuddyContracts.Transaction] = []
        for transaction in transactions {
            let day = calendar.startOfDay(for: transaction.date)
            if day == currentDay {
                bucket.append(transaction)
            } else {
                if let currentDay {
                    days.append(TransactionDay(id: currentDay, transactions: bucket))
                }
                currentDay = day
                bucket = [transaction]
            }
        }
        if let currentDay {
            days.append(TransactionDay(id: currentDay, transactions: bucket))
        }
        groupedTransactions = days
    }

    private var searchTask: Task<Void, Never>?

    /// Prepares the dedicated search surface: loads categories (so result rows can show
    /// category names) and the recent transactions shown by default, before any query is
    /// typed.
    func prepareForSearch() async {
        await loadCategoriesIfNeeded()
        if viewState == .idle {
            await reload()
        }
    }

    /// Clears the active query and restores the recent-transactions list (the search
    /// surface's default content) — cancels any in-flight search first.
    func clearSearch() {
        searchTask?.cancel()
        // Reset the query synchronously (mirrors `removeFilter`) so callers and tests see the
        // cleared state immediately; only the reload to the recent-transactions list defers
        // into the task.
        activeFilters.query = nil
        draftFilters.query = nil
        searchTask = Task { await reload() }
    }

    func updateSearch(_ text: String) {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            activeFilters.query = normalized.isEmpty ? nil : normalized
            draftFilters.query = activeFilters.query
            await reload()
        }
    }

    /// The query mirroring the user's active filters. Backs filter-state reconstruction
    /// (`reloadAfterMutation`/`invalidatedQuery`) so the default end cap below never leaks
    /// into the visible filter chips.
    private func currentQuery(page: Int) -> TransactionListQuery {
        TransactionListQuery(
            page: page,
            size: 20,
            query: activeFilters.query,
            categoryId: activeFilters.categoryId,
            start: activeFilters.start,
            end: activeFilters.end,
            type: activeFilters.type,
            sort: activeFilters.sort
        )
    }

    /// `currentQuery` with the default end-of-tomorrow upper bound applied when the user
    /// hasn't picked an explicit end date. Capping the request at tomorrow keeps transactions
    /// dated further out off the list entirely, so the view needs no special future handling —
    /// the newest day group is at most tomorrow. Applied only at the network boundary (not in
    /// `currentQuery`) so it stays out of `activeFilters` and the filter chips.
    private func listRequestQuery(page: Int) -> TransactionListQuery {
        var query = currentQuery(page: page)
        if query.end == nil {
            query.end = defaultEndDate
        }
        return query
    }

    /// Inclusive upper bound for the default list request: the start of tomorrow. The repository
    /// formats `end` as a `yyyy-MM-dd` local date, so any instant tomorrow includes all of
    /// tomorrow's transactions.
    private var defaultEndDate: Date {
        let calendar = Calendar.current
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)) ?? .now
    }

    private var defaultCurrencyCode: String {
        userPreferencesStore.preferences?.currency ?? Locale.current.currency?.identifier ?? "USD"
    }
}

extension TransactionsFeatureModel.Filters {
    init(options: TransactionsLaunchOptions, calendar: Calendar = .current) {
        let interval = options.timeRange?.interval(calendar: calendar)
        self.init(
            categoryId: options.categoryId,
            start: interval?.start,
            end: interval?.end,
            type: options.type.map { transactionType(from: $0) }
        )
    }
}

private extension AddTransactionPrefill {
    func normalizedCurrency(defaultCurrencyCode: String) -> String {
        let trimmed = currency?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        return trimmed.isEmpty ? defaultCurrencyCode : trimmed
    }

    var normalizedNote: String? {
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}

private nonisolated func transactionType(from kind: TransactionKind) -> TransactionType {
    switch kind {
    case .expense:
        .expense
    case .income:
        .income
    }
}
