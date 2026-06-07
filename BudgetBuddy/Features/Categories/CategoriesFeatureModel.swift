import BudgetBuddyContracts
import BudgetBuddyShared
import BudgetBuddySharedUI
import FactoryKit
import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class CategoriesFeatureModel {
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
        case editor(EditorMode)

        var id: String {
            switch self {
            case .editor(let mode):
                "editor-\(mode.id)"
            }
        }
    }

    private let repository: CategoriesRepository
    private let transactionsRepository: TransactionsRepository

    private(set) var categories: [BudgetBuddyContracts.Category] = []
    /// Currency used to render category budgets, derived from the user's
    /// transactions so it matches the Dashboard, Charts and Transactions screens.
    private(set) var displayCurrency: String = CurrencyResolver.fallback
    private(set) var pageMeta: PaginationMeta?
    private(set) var viewState: ViewState = .idle
    private(set) var isRefreshing = false
    private(set) var isLoadingMore = false
    private(set) var isSaving = false
    private(set) var editorErrorMessage: String?
    private(set) var presentedSheet: Sheet?
    private(set) var deleteConfirmationID: UUID?
    private(set) var editorMode: EditorMode = .create
    struct CategoryDraft: Equatable {
        var name: String = ""
        var monthlyBudget: Int64?
    }

    var editorDraft: CategoryDraft = CategoryDraft()
    /// Snapshot of the draft as the editor was opened, used to detect unsaved edits
    /// (see `hasEditorChanges`). Captured in `presentCreate`/`presentEdit`.
    private(set) var originalEditorDraft: CategoryDraft = CategoryDraft()

    init(
        repository: CategoriesRepository? = nil,
        transactionsRepository: TransactionsRepository? = nil
    ) {
        self.repository = repository ?? Container.shared.categoriesRepository()
        self.transactionsRepository = transactionsRepository ?? Container.shared.transactionsRepository()
    }

    var canLoadMore: Bool {
        guard let pageMeta else { return false }
        return Int64(categories.count) < pageMeta.total
    }

    var trimmedCategoryName: String {
        editorDraft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var nameValidationError: String? {
        SchemaValidation.error(for: trimmedCategoryName, against: CategoryWrite.nameRule, label: "Name")
    }

    var budgetValidationError: String? {
        guard let monthlyBudget = editorDraft.monthlyBudget else { return nil }
        return SchemaValidation.error(
            for: monthlyBudget,
            against: CategoryWrite.monthlyBudgetRule,
            label: "Budget",
            format: { TransactionAmountFormatter.decimalString(fromMinorUnits: $0) }
        )
    }

    /// First schema-validation failure for the category draft, or `nil` when it can be submitted.
    var categoryValidationError: String? { nameValidationError ?? budgetValidationError }

    /// Whether the editor draft satisfies the schema rules and can be submitted.
    var canSaveCategory: Bool { categoryValidationError == nil }

    /// Whether the draft differs from the values the editor opened with. Drives the Save
    /// button so an unchanged category can't be re-submitted.
    var hasEditorChanges: Bool { editorDraft != originalEditorDraft }

    func loadIfNeeded() async {
        guard viewState == .idle else {
            Logger.ui.debug("categories: loadIfNeeded skipped, state=\(String(describing: self.viewState))")
            return
        }
        await reload()
    }

    func reload() async {
        Logger.ui.debug("categories: reload")
        viewState = .loading
        do {
            async let currency: Void = refreshDisplayCurrency()
            let page = try await repository.fetchFirstPage()
            applyPage(page)
            await currency
            Logger.ui.debug("categories: loaded \(page.items.count) items")
        } catch {
            Logger.ui.error("categories: reload error — \(error)")
            categories.removeAll()
            pageMeta = nil
            viewState = .error((error as? AppError) ?? .transport(error.localizedDescription))
        }
    }

    func refresh() async {
        isRefreshing = true
        defer { isRefreshing = false }
        await reload()
    }

    func loadMoreIfNeeded(currentItem item: BudgetBuddyContracts.Category) async {
        guard canLoadMore, !isLoadingMore, let pageMeta else { return }
        guard item.id == categories.last?.id else { return }

        isLoadingMore = true
        defer { isLoadingMore = false }

        do {
            let nextPage = pageMeta.page + 1
            Logger.ui.debug("categories: loadMore page=\(nextPage)")
            let page = try await repository.fetchPage(nextPage)
            categories.append(contentsOf: page.items)
            self.pageMeta = page.meta
        } catch {
            Logger.ui.error("categories: loadMore error — \(error)")
            if case .loaded = viewState {
                viewState = .error((error as? AppError) ?? .transport(error.localizedDescription))
            }
        }
    }

    func presentCreate() {
        editorMode = .create
        editorDraft = CategoryDraft()
        originalEditorDraft = editorDraft
        editorErrorMessage = nil
        presentedSheet = .editor(.create)
    }

    func presentEdit(categoryId: UUID) async {
        editorMode = .edit(categoryId)
        editorErrorMessage = nil
        isSaving = true

        do {
            let category = try await repository.get(categoryId: categoryId)
            editorDraft = CategoryDraft(name: category.name, monthlyBudget: category.monthlyBudget)
            originalEditorDraft = editorDraft
            presentedSheet = .editor(.edit(categoryId))
        } catch {
            viewState = .error((error as? AppError) ?? .transport(error.localizedDescription))
        }

        isSaving = false
    }

    func dismissSheet() {
        presentedSheet = nil
        editorErrorMessage = nil
    }

    func requestDelete(categoryId: UUID) {
        deleteConfirmationID = categoryId
    }

    func cancelDelete() {
        deleteConfirmationID = nil
    }

    func confirmDelete() async {
        guard let categoryId = deleteConfirmationID else { return }
        deleteConfirmationID = nil

        Logger.ui.debug("categories: confirmDelete id=\(categoryId)")
        let snapshot = categories
        categories.removeAll { $0.id == categoryId }
        if categories.isEmpty {
            viewState = .loading
        }

        do {
            try await repository.delete(categoryId: categoryId)
            await reloadAfterMutation()
        } catch {
            Logger.ui.error("categories: delete error — \(error)")
            categories = snapshot
            // The delete is triggered from the list, where the editor sheet (the only surface
            // that renders `editorErrorMessage`) is not mounted. Route the failure to
            // `viewState` so the list's inline error banner shows it — and map to `AppError`
            // so transport vs. problem-detail messaging matches the rest of the model. The
            // restored snapshot is always non-empty (we just removed an existing row), so the
            // banner renders rather than the full-screen error state.
            viewState = .error((error as? AppError) ?? .transport(error.localizedDescription))
        }
    }

    func saveEditor() async {
        if let validationError = categoryValidationError {
            editorErrorMessage = validationError
            return
        }
        let trimmedName = trimmedCategoryName

        isSaving = true
        editorErrorMessage = nil
        defer { isSaving = false }

        do {
            switch editorMode {
            case .create:
                Logger.ui.debug("categories: saveEditor create")
                _ = try await repository.create(name: trimmedName, monthlyBudget: editorDraft.monthlyBudget)
            case .edit(let categoryId):
                Logger.ui.debug("categories: saveEditor edit id=\(categoryId)")
                _ = try await repository.update(categoryId: categoryId, name: trimmedName, monthlyBudget: editorDraft.monthlyBudget)
            }
            Logger.ui.info("categories: saved successfully")
            presentedSheet = nil
            await reloadAfterMutation()
        } catch {
            Logger.ui.error("categories: save error — \(error)")
            editorErrorMessage = error.localizedDescription
        }
    }

    private func reloadAfterMutation() async {
        await reload()
    }

    /// Infers the budget display currency from the user's transactions. Failures
    /// are non-fatal — the category list keeps the locale fallback currency.
    private func refreshDisplayCurrency() async {
        do {
            let page = try await transactionsRepository.list(query: TransactionListQuery(size: 50))
            displayCurrency = CurrencyResolver.primary(from: page.items)
        } catch {
            Logger.ui.debug("categories: displayCurrency fetch failed — \(error)")
        }
    }

    private func applyPage(_ page: PaginatedCategories) {
        categories = page.items
        pageMeta = page.meta
        viewState = page.items.isEmpty ? .empty : .loaded
    }
}
