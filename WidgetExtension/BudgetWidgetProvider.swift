import AppIntents
import BudgetBuddyShared
import WidgetKit
import SwiftUI

struct BudgetWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    let timeRange: TimeRange
    let hasData: Bool
}

struct BudgetWidgetProvider: AppIntentTimelineProvider {
    typealias Entry = BudgetWidgetEntry
    typealias Intent = SelectTimeRangeIntent

    func placeholder(in context: Context) -> BudgetWidgetEntry {
        .init(date: .now, snapshot: .placeholder, timeRange: .thisMonth, hasData: true)
    }

    func snapshot(for config: SelectTimeRangeIntent, in context: Context) async -> BudgetWidgetEntry {
        let loaded = WidgetSnapshotStore.load(for: config.timeRange)
        return .init(date: .now, snapshot: loaded ?? .placeholder, timeRange: config.timeRange, hasData: loaded != nil)
    }

    func timeline(for config: SelectTimeRangeIntent, in context: Context) async -> Timeline<BudgetWidgetEntry> {
        let loaded = WidgetSnapshotStore.load(for: config.timeRange)
        let entry = BudgetWidgetEntry(date: .now, snapshot: loaded ?? .placeholder, timeRange: config.timeRange, hasData: loaded != nil)
        let refresh = Calendar.current.date(byAdding: .minute, value: 15, to: .now)!
        return Timeline(entries: [entry], policy: .after(refresh))
    }
}
