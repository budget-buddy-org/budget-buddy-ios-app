import BudgetBuddyShared
import Foundation
import Testing

@Suite("AppIntentHandoffStore")
struct AppIntentHandoffStoreTests {
    @Test("app group handoff store saves loads and clears add transaction handoff")
    func appGroupStoreSavesLoadsAndClearsAddTransactionHandoff() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AppIntentHandoffStoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = AppGroupAppIntentHandoffStore(containerURL: directory)
        let handoff = AppIntentHandoff.addTransaction(AddTransactionPrefill())

        try store.save(handoff)

        #expect(try store.load() == handoff)

        store.clear()

        #expect(try store.load() == nil)
    }
}
