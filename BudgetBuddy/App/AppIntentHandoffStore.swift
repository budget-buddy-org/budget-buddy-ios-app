import BudgetBuddyShared
import Foundation

nonisolated final class UserDefaultsAppIntentHandoffStore: AppIntentHandoffStoring, @unchecked Sendable {
    private enum Keys {
        static let handoff = "appIntentHandoff"
    }

    private let defaults: UserDefaults
    private let sharedStore: AppIntentHandoffStoring
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(
        defaults: UserDefaults = .standard,
        sharedStore: AppIntentHandoffStoring = AppGroupAppIntentHandoffStore()
    ) {
        self.defaults = defaults
        self.sharedStore = sharedStore
    }

    func save(_ handoff: AppIntentHandoff) throws {
        do {
            try sharedStore.save(handoff)
        } catch {
            let data = try encoder.encode(handoff)
            defaults.set(data, forKey: Keys.handoff)
        }
    }

    func load() throws -> AppIntentHandoff? {
        if let handoff = try sharedStore.load() {
            return handoff
        }
        guard let data = defaults.data(forKey: Keys.handoff) else { return nil }
        return try decoder.decode(AppIntentHandoff.self, from: data)
    }

    func clear() {
        sharedStore.clear()
        defaults.removeObject(forKey: Keys.handoff)
    }
}
