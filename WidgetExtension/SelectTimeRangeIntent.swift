import AppIntents
import BudgetBuddyShared

struct SelectTimeRangeIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Time Range"
    static var description = IntentDescription("Choose the time period to display.")

    @Parameter(title: "Range", default: TimeRange.thisMonth)
    var timeRange: TimeRange
}
