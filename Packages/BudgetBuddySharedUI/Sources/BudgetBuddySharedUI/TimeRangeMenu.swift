import SwiftUI

/// Shared date-period selector used by the Dashboard and Charts toolbars.
///
/// Shows preset `TimeRange` options with a checkmark on the active selection.
/// An additional "Specific Month…" entry triggers `isPickingMonth`, which the
/// parent view should back with a `.sheet` presenting `MonthYearPickerSheet`.
/// Lifting the sheet to the parent avoids the known SwiftUI limitation where
/// `.sheet` modifiers inside `ToolbarItem` subtrees are silently ignored.
public struct TimeRangeMenu: View {
    @Binding public var selection: TimeRange
    @Binding public var customMonth: Date?
    @Binding public var isPickingMonth: Bool

    public init(
        selection: Binding<TimeRange>,
        customMonth: Binding<Date?> = .constant(nil),
        isPickingMonth: Binding<Bool> = .constant(false)
    ) {
        _selection      = selection
        _customMonth    = customMonth
        _isPickingMonth = isPickingMonth
    }

    private var menuLabel: String {
        if let month = customMonth {
            month.formatted(.dateTime.month(.abbreviated).year())
        } else {
            selection.title
        }
    }

    public var body: some View {
        Menu {
            TimeRangeMenuItems(
                selection: $selection,
                customMonth: $customMonth,
                isPickingMonth: $isPickingMonth
            )
        } label: {
            Label(menuLabel, systemImage: "calendar")
        }
    }
}
