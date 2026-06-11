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

    private let store: CategoryStore
    private let transactionsRepository: TransactionsRepository

    /// The category collection, read straight from the shared `CategoryStore` so the tab always
    /// reflects categories created/edited elsewhere (e.g. the transaction editor).
    var categories: [BudgetBuddyContracts.Category] { store.categories }
    /// Currency used to render category budgets, derived from the user's
    /// transactions so it matches the Dashboard, Charts and Transactions screens.
    private(set) var displayCurrency: String = CurrencyResolver.fallback
    private(set) var viewState: ViewState = .idle
    private(set) var isRefreshing = false
    private(set) var isSaving = false
    private(set) var editorErrorMessage: String?
    private(set) var presentedSheet: Sheet?
    private(set) var deleteConfirmationID: UUID?
    /// A discrete action the user just triggered (delete a row, open the editor) failed.
    /// Surfaced as a native alert — see `errorAlert`. Distinct from `transientErrorMessage`
    /// (background refresh failures shown as a toast) and inline field validation.
    private(set) var actionErrorMessage: String?
    /// A background refresh/pagination failed while existing data is still on screen. Surfaced
    /// as a non-blocking toast — see `errorToast` — so a transient hiccup degrades gracefully.
    private(set) var transientErrorMessage: String?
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
        store: CategoryStore? = nil,
        transactionsRepository: TransactionsRepository? = nil
    ) {
        self.store = store ?? Container.shared.categoryStore()
        self.transactionsRepository = transactionsRepository ?? Container.shared.transactionsRepository()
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
        let hadData = !categories.isEmpty
        if !hadData { viewState = .loading }
        async let currency: Void = refreshDisplayCurrency()
        do {
            let items = try await store.reload()
            await currency
            viewState = items.isEmpty ? .empty : .loaded
            Logger.ui.debug("categories: loaded \(items.count) items")
        } catch {
            await currency
            Logger.ui.error("categories: reload error — \(error)")
            // With nothing on screen, surface a full error state. If a previous list is still
            // showing (the store keeps the last-good list on failure), degrade gracefully: keep
            // the list and report the hiccup as a transient toast instead of blanking the screen.
            if categories.isEmpty {
                viewState = .error(.from(error))
            } else {
                viewState = .loaded
                transientErrorMessage = AppError.from(error).localizedDescription
            }
        }
    }

    func refresh() async {
        isRefreshing = true
        defer { isRefreshing = false }
        await reload()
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

        // The store is the single source of truth and is already loaded (the row being edited
        // came from it), so the category is in memory — no network round-trip needed.
        guard let category = store.category(id: categoryId) else {
            actionErrorMessage = AppError.transport("That category is no longer available.").localizedDescription
            return
        }
        editorDraft = CategoryDraft(name: category.name, monthlyBudget: category.monthlyBudget)
        originalEditorDraft = editorDraft
        presentedSheet = .editor(.edit(categoryId))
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

    func confirmDelete(categoryId: UUID) async {
        Logger.ui.debug("categories: confirmDelete id=\(categoryId)")
        // The store removes the row optimistically (so it animates out immediately) and restores
        // it if the network delete fails. When this is the last row, show the loading state
        // during the in-flight delete so the "No Categories" empty state doesn't flash before the
        // deletion is confirmed.
        let willEmptyList = categories.count == 1 && categories.first?.id == categoryId
        if willEmptyList { viewState = .loading }

        do {
            try await store.delete(id: categoryId)
            viewState = categories.isEmpty ? .empty : .loaded
        } catch {
            Logger.ui.error("categories: delete error — \(error)")
            // The store has already restored the list; bring the view back to .loaded and report
            // the failed delete as a discrete-action alert.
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
                _ = try await store.create(name: trimmedName, monthlyBudget: editorDraft.monthlyBudget)
            case .edit(let categoryId):
                Logger.ui.debug("categories: saveEditor edit id=\(categoryId)")
                _ = try await store.update(id: categoryId, name: trimmedName, monthlyBudget: editorDraft.monthlyBudget)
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
        // Re-fetch so the list reconciles to the backend's canonical ordering after a create/edit.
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
}
