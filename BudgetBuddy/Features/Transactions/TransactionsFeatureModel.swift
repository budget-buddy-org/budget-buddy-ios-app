import BudgetBuddyContracts
import FactoryKit
import Foundation
import Observation
import OSLog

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
    private let categoriesRepository: CategoriesRepository

    private(set) var transactions: [BudgetBuddyContracts.Transaction] = []
    private(set) var groupedTransactions: [TransactionDay] = []
    private(set) var categories: [BudgetBuddyContracts.Category] = []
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
    var editorDraft = TransactionDraft()
    private(set) var editorMode: EditorMode = .create

    init(
        transactionsRepository: TransactionsRepository? = nil,
        categoriesRepository: CategoriesRepository? = nil
    ) {
        self.transactionsRepository = transactionsRepository ?? Container.shared.transactionsRepository()
        self.categoriesRepository = categoriesRepository ?? Container.shared.categoriesRepository()
    }

    var canLoadMore: Bool {
        guard let pageMeta else { return false }
        return Int64(transactions.count) < pageMeta.total
    }

    var activeFilterSummary: String? {
        var parts: [String] = []
        if let q = activeFilters.query, !q.isEmpty {
            parts.append("\"\(q)\"")
        }
        if let categoryId, let category = categories.first(where: { $0.id == categoryId }) {
            parts.append(category.name)
        }
        if startDate != nil || endDate != nil {
            parts.append("Date range")
        }
        if let type = activeFilters.type {
            parts.append(type.rawValue.capitalized)
        }
        if activeFilters.sort == .asc {
            parts.append("Oldest first")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var categoryId: UUID? { activeFilters.categoryId }
    private var startDate: Date? { activeFilters.start }
    private var endDate: Date? { activeFilters.end }

    /// Whether the current editor draft satisfies the schema rules and can be submitted.
    /// Drives the Save button's enabled state so invalid input never reaches the network.
    var canSaveTransaction: Bool { editorDraft.validationError == nil }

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
            let page = try await transactionsRepository.list(query: currentQuery(page: 0))
            applyReload(page)
            Logger.ui.debug("transactions: loaded \(page.items.count) items")
        } catch {
            Logger.ui.error("transactions: reload error — \(error)")
            transactions.removeAll()
            pageMeta = nil
            viewState = .error((error as? AppError) ?? .transport(error.localizedDescription))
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
            let page = try await transactionsRepository.list(query: currentQuery(page: nextPage))
            transactions.append(contentsOf: page.items)
            self.pageMeta = page.meta
            rebuildGroupedTransactions()
        } catch {
            Logger.ui.error("transactions: loadMore error — \(error)")
            if case .loaded = viewState {
                viewState = .error((error as? AppError) ?? .transport(error.localizedDescription))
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

    func presentCreate() async {
        await loadCategoriesIfNeeded()
        editorMode = .create
        editorDraft = TransactionDraft(
            categoryId: nil,
            amountMinorUnits: nil,
            type: .expense,
            currency: defaultCurrencyCode,
            date: .now,
            description: ""
        )
        editorErrorMessage = nil
        presentedSheet = .editor(.create)
    }

    func presentEdit(transactionID: UUID) async {
        await loadCategoriesIfNeeded()
        editorMode = .edit(transactionID)
        editorErrorMessage = nil
        isSaving = true

        do {
            let transaction = try await transactionsRepository.get(transactionID: transactionID)
            editorDraft = TransactionDraft(transaction: transaction)
            presentedSheet = .editor(.edit(transactionID))
        } catch {
            viewState = .error((error as? AppError) ?? .transport(error.localizedDescription))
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
            let created = try await categoriesRepository.create(name: name, monthlyBudget: nil)
            categories.append(created)
            categories.sort { $0.name < $1.name }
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
            viewState = snapshot.isEmpty ? .empty : .loaded
            editorErrorMessage = error.localizedDescription
        }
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
        guard categories.isEmpty else { return }
        do {
            categories = try await categoriesRepository.fetchAll()
            categoriesErrorMessage = nil
        } catch {
            categoriesErrorMessage = error.localizedDescription
        }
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

    private var defaultCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }
}
