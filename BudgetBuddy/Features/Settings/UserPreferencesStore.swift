import BudgetBuddyContracts
import FactoryKit
import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class UserPreferencesStore {
    enum LoadState: Equatable {
        case idle
        case loading
        case loaded
        case failed(AppError)
    }

    private let repository: UserPreferencesRepository

    private(set) var preferences: UserPreferences?
    private(set) var loadState: LoadState = .idle
    private(set) var isSaving = false

    nonisolated init(repository: UserPreferencesRepository? = nil) {
        self.repository = repository ?? Container.shared.userPreferencesRepository()
    }

    func loadIfNeeded() async {
        switch loadState {
        case .loading, .loaded:
            return
        case .idle, .failed:
            await load()
        }
    }

    @discardableResult
    func reload() async -> UserPreferences? {
        await load()
        return preferences
    }

    func update(language: String, currency: String, timezone: String) async throws {
        let write = UserPreferencesWrite(language: language, currency: currency, timezone: timezone)
        isSaving = true
        defer { isSaving = false }
        let updated = try await repository.updatePreferences(write)
        preferences = updated
        Logger.ui.debug("userPreferencesStore: updated currency=\(currency) language=\(language)")
    }

    /// Resets stored preferences and load state; called on sign-out so the next
    /// sign-in fetches fresh values from the server.
    func clear() {
        preferences = nil
        loadState = .idle
        Logger.ui.debug("userPreferencesStore: cleared")
    }

    private func load() async {
        loadState = .loading
        do {
            let fetched = try await repository.fetchPreferences()
            preferences = fetched
            loadState = .loaded
            Logger.ui.debug("userPreferencesStore: loaded currency=\(fetched.currency) language=\(fetched.language)")
        } catch {
            // The server returns null fields for new accounts that have never saved preferences,
            // which makes decoding fail. Show device-derived defaults so the UI stays usable;
            // the first explicit save will create the server row with all required fields set.
            let appError = AppError.from(error)
            Logger.ui.warning("userPreferencesStore: load failed, using device defaults — \(appError)")
            preferences = Self.deviceDefaults()
            loadState = .loaded
        }
    }

    private static func deviceDefaults() -> UserPreferences {
        UserPreferences(
            language: Locale.current.language.languageCode?.identifier ?? "en",
            currency: Locale.current.currency?.identifier ?? "USD",
            timezone: TimeZone.current.identifier
        )
    }
}
