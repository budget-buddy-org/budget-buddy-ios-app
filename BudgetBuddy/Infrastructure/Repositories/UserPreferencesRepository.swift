import BudgetBuddyContracts
import Foundation
import OSLog

nonisolated protocol UserPreferencesRepository: Sendable {
    func fetchPreferences() async throws -> UserPreferences
    func updatePreferences(_ write: UserPreferencesWrite) async throws -> UserPreferences
}

nonisolated struct LiveUserPreferencesRepository: UserPreferencesRepository {
    private let client: AuthenticatedContractsClient
    private let errorMapper: ErrorMapper

    init(client: AuthenticatedContractsClient, errorMapper: ErrorMapper = ErrorMapper()) {
        self.client = client
        self.errorMapper = errorMapper
    }

    func fetchPreferences() async throws -> UserPreferences {
        Logger.core.debug("userPreferences.fetch")
        do {
            return try await UsersAPI.getCurrentUserPreferences(apiConfiguration: client.apiConfiguration())
        } catch {
            Logger.core.error("userPreferences.fetch: error — \(error)")
            throw errorMapper.map(error)
        }
    }

    func updatePreferences(_ write: UserPreferencesWrite) async throws -> UserPreferences {
        Logger.core.debug("userPreferences.update: currency=\(write.currency) language=\(write.language)")
        do {
            return try await UsersAPI.updateCurrentUserPreferences(
                userPreferencesWrite: write,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            Logger.core.error("userPreferences.update: error — \(error)")
            throw errorMapper.map(error)
        }
    }
}
