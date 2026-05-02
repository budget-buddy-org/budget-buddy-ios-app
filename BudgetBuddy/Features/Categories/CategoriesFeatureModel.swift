import BudgetBuddyContracts
import FactoryKit
import Foundation
import Observation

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

    private(set) var categories: [BudgetBuddyContracts.Category] = []
    private(set) var pageMeta: PaginationMeta?
    private(set) var viewState: ViewState = .idle
    private(set) var isRefreshing = false
    private(set) var isLoadingMore = false
    private(set) var isSaving = false
    private(set) var editorErrorMessage: String?
    private(set) var presentedSheet: Sheet?
    private(set) var deleteConfirmationID: UUID?
    private(set) var editorMode: EditorMode = .create
    var editorDraft: String = ""

    init(repository: CategoriesRepository? = nil) {
        self.repository = repository ?? Container.shared.categoriesRepository()
    }

    var canLoadMore: Bool {
        guard let pageMeta else { return false }
        return Int64(categories.count) < pageMeta.total
    }

    func loadIfNeeded() async {
        guard viewState == .idle else { return }
        await reload()
    }

    func reload() async {
        viewState = .loading
        do {
            let page = try await repository.fetchFirstPage()
            applyPage(page)
        } catch {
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
            let page = try await repository.fetchPage(nextPage)
            categories.append(contentsOf: page.items)
            self.pageMeta = page.meta
        } catch {
            if case .loaded = viewState {
                viewState = .error((error as? AppError) ?? .transport(error.localizedDescription))
            }
        }
    }

    func presentCreate() {
        editorMode = .create
        editorDraft = ""
        editorErrorMessage = nil
        presentedSheet = .editor(.create)
    }

    func presentEdit(categoryId: UUID) async {
        editorMode = .edit(categoryId)
        editorErrorMessage = nil
        isSaving = true

        do {
            let category = try await repository.get(categoryId: categoryId)
            editorDraft = category.name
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

        let snapshot = categories
        categories.removeAll { $0.id == categoryId }
        if categories.isEmpty {
            viewState = .loading
        }

        do {
            try await repository.delete(categoryId: categoryId)
            await reloadAfterMutation()
        } catch {
            categories = snapshot
            viewState = snapshot.isEmpty ? .empty : .loaded
            editorErrorMessage = error.localizedDescription
        }
    }

    func saveEditor() async {
        let trimmedName = editorDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            editorErrorMessage = "Name is required."
            return
        }

        isSaving = true
        editorErrorMessage = nil
        defer { isSaving = false }

        do {
            switch editorMode {
            case .create:
                _ = try await repository.create(name: trimmedName)
            case .edit(let categoryId):
                _ = try await repository.update(categoryId: categoryId, name: trimmedName)
            }
            presentedSheet = nil
            await reloadAfterMutation()
        } catch {
            editorErrorMessage = error.localizedDescription
        }
    }

    private func reloadAfterMutation() async {
        await reload()
    }

    private func applyPage(_ page: PaginatedCategories) {
        categories = page.items
        pageMeta = page.meta
        viewState = page.items.isEmpty ? .empty : .loaded
    }
}
