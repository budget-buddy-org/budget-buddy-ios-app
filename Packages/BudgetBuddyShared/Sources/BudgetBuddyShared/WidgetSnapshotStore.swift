import Foundation

public enum WidgetSnapshotStore {
    private static let groupID  = "group.org.BudgetBuddy.shared"
    private static let filename = "widget-snapshot.json"

    public static func save(_ snapshot: WidgetSnapshot) throws {
        guard let url = containerURL(filename: filename) else { return }
        let data = try JSONEncoder().encode(snapshot)
        try data.write(to: url, options: .atomic)
    }

    public static func load() -> WidgetSnapshot? {
        guard let url = containerURL(filename: filename),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    public static func save(_ snapshot: WidgetSnapshot, for range: TimeRange) throws {
        guard let url = containerURL(filename: rangeFilename(range)) else { return }
        let data = try JSONEncoder().encode(snapshot)
        try data.write(to: url, options: .atomic)
    }

    public static func load(for range: TimeRange) -> WidgetSnapshot? {
        guard let url = containerURL(filename: rangeFilename(range)),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    private static func rangeFilename(_ range: TimeRange) -> String {
        "widget-snapshot-\(range.rawValue).json"
    }

    private static func containerURL(filename: String) -> URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: groupID)?
            .appendingPathComponent(filename)
    }
}
