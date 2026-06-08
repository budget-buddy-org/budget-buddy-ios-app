import Foundation

public enum AppIntentHandoff: Codable, Equatable, Sendable {
    case openDashboard(range: TimeRange?)
    case openTransactions(TransactionsLaunchOptions)
    case addTransaction(AddTransactionPrefill)
}

public protocol AppIntentHandoffStoring: Sendable {
    func save(_ handoff: AppIntentHandoff) throws
    func load() throws -> AppIntentHandoff?
    func clear()
}

public final class AppGroupAppIntentHandoffStore: AppIntentHandoffStoring, @unchecked Sendable {
    public static let defaultGroupIdentifier = "group.org.BudgetBuddy.shared"
    public static let defaultFilename = "app-intent-handoff.json"

    private let containerURLProvider: @Sendable () -> URL?
    private let filename: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public convenience init(
        groupIdentifier: String = defaultGroupIdentifier,
        filename: String = defaultFilename
    ) {
        self.init(filename: filename) {
            FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupIdentifier)
        }
    }

    public convenience init(containerURL: URL, filename: String = defaultFilename) {
        self.init(filename: filename) {
            containerURL
        }
    }

    private init(filename: String, containerURLProvider: @escaping @Sendable () -> URL?) {
        self.filename = filename
        self.containerURLProvider = containerURLProvider
    }

    public func save(_ handoff: AppIntentHandoff) throws {
        guard let url = handoffURL else { throw AppIntentHandoffStoreError.missingAppGroupContainer }
        let data = try encoder.encode(handoff)
        try data.write(to: url, options: .atomic)
    }

    public func load() throws -> AppIntentHandoff? {
        guard let url = handoffURL, FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        return try decoder.decode(AppIntentHandoff.self, from: data)
    }

    public func clear() {
        guard let url = handoffURL else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private var handoffURL: URL? {
        containerURLProvider()?.appendingPathComponent(filename)
    }
}

public enum AppIntentHandoffStoreError: LocalizedError, Sendable {
    case missingAppGroupContainer

    public var errorDescription: String? {
        switch self {
        case .missingAppGroupContainer:
            "The shared App Group container is unavailable."
        }
    }
}
