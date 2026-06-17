import SwiftUI

/// The selectable rows shared by every time-period menu: the preset `TimeRange`
/// options (with a checkmark on the active one) plus a "Specific Month…" entry
/// that triggers `isPickingMonth`.
///
/// Hosted inside a `Menu` by callers — the toolbar `TimeRangeMenu` and the
/// on-page `MonthNavigatorHeader` both embed these items so the option list
/// stays defined in one place.
public struct TimeRangeMenuItems: View {
    @Binding public var selection: TimeRange
    @Binding public var customMonth: Date?
    @Binding public var isPickingMonth: Bool

    public init(
        selection: Binding<TimeRange>,
        customMonth: Binding<Date?>,
        isPickingMonth: Binding<Bool>
    ) {
        _selection      = selection
        _customMonth    = customMonth
        _isPickingMonth = isPickingMonth
    }

    public var body: some View {
        ForEach(TimeRange.allCases) { range in
            Button {
                customMonth = nil
                selection = range
            } label: {
                if customMonth == nil && selection == range {
                    Label(range.title, systemImage: "checkmark")
                } else {
                    Text(range.title)
                }
            }
        }

        Divider()

        Button {
            isPickingMonth = true
        } label: {
            if let month = customMonth {
                Label(month.formatted(.dateTime.month(.wide).year()), systemImage: "checkmark")
            } else {
                Label("Specific Month\u{2026}", systemImage: "calendar.badge.clock")
            }
        }
    }
}
