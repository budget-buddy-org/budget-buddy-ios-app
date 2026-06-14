import BudgetBuddyContracts
import FactoryKit
import Foundation
import Observation
import OSLog

/// Single source of truth for the user's category collection.
///
/// Both the Categories management screen (`CategoriesFeatureModel`) and the transaction
/// editor's category picker (`TransactionsFeatureModel`) read from — and mutate through — this
/// one store. Because it's `@Observable`, a category created, renamed, or deleted in either
/// place propagates to every screen automatically. Previously each feature model held its own
/// private `categories` array, so a category added from the transaction editor never appeared
/// on the Categories tab (and vice versa) until a manual refresh.
///
/// Categories are a small, bounded set (and are already fetched wholesale by the editor and the
/// dashboard), so the store holds the **full** list — there is no pagination. Callers that have
/// already triggered a load read the cached list instantly.
@MainActor
@Observable
final class CategoryStore {
    enum LoadState: Equatable {
        case idle
        case loading
        case loaded
        case failed(AppError)
    }

    private let repository: CategoriesRepository

    /// The canonical category list. Observers re-render whenever it changes.
    private(set) var categories: [BudgetBuddyContracts.Category] = []
    private(set) var loadState: LoadState = .idle

    nonisolated init(repository: CategoriesRepository? = nil) {
        self.repository = repository ?? Container.shared.categoriesRepository()
    }

    /// Loads the full list once. No-op while loading or once loaded; retries after a failure so a
    /// transient first-load error can recover on the next call.
    func loadIfNeeded() async throws {
        switch loadState {
        case .loading, .loaded:
            return
        case .idle, .failed:
            try await reload()
        }
    }

    /// Force-refreshes the full list from the backend. On failure the last-good list is left
    /// intact — an open picker keeps working — and the (mapped) error is rethrown for the caller
    /// to surface however it sees fit.
    @discardableResult
    func reload() async throws -> [BudgetBuddyContracts.Category] {
        Logger.ui.debug("categoryStore: reload")
        loadState = .loading
        do {
            let all = try await repository.fetchAll()
            categories = all
            loadState = .loaded
            Logger.ui.debug("categoryStore: loaded \(all.count) items")
            return all
        } catch {
            let appError = AppError.from(error)
            Logger.ui.error("categoryStore: reload error — \(error)")
            loadState = .failed(appError)
            throw appError
        }
    }

    /// Creates a category, appends it to the canonical list, and returns it. The list reconciles
    /// to the backend's ordering on the next `reload()`.
    @discardableResult
    func create(name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category {
        let created = try await repository.create(name: name, monthlyBudget: monthlyBudget)
        upsert(created)
        return created
    }

    /// Updates a category and replaces it in place (preserving its position).
    @discardableResult
    func update(id: UUID, name: String, monthlyBudget: Int64?) async throws -> BudgetBuddyContracts.Category {
        let updated = try await repository.update(categoryId: id, name: name, monthlyBudget: monthlyBudget)
        upsert(updated)
        return updated
    }

    /// Optimistically removes the category so every observer updates immediately, persists the
    /// deletion, and restores the prior list on failure (rethrowing the mapped error).
    func delete(id: UUID) async throws {
        let snapshot = categories
        categories.removeAll { $0.id == id }
        do {
            try await repository.delete(categoryId: id)
        } catch {
            categories = snapshot
            throw AppError.from(error)
        }
    }

    func category(id: UUID) -> BudgetBuddyContracts.Category? {
        categories.first { $0.id == id }
    }

    private func upsert(_ category: BudgetBuddyContracts.Category) {
        if let index = categories.firstIndex(where: { $0.id == category.id }) {
            categories[index] = category
        } else {
            categories.append(category)
        }
    }
}
