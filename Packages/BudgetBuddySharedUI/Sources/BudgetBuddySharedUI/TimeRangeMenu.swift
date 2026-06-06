import SwiftUI

/// Shared date-period selector used by the Dashboard and Charts toolbars, so both
/// screens present the same options with the same affordance. The `Picker` inside
/// the `Menu` marks the current selection with a checkmark.
public struct TimeRangeMenu: View {
    @Binding public var selection: TimeRange

    public init(selection: Binding<TimeRange>) {
        self._selection = selection
    }

    public var body: some View {
        Menu {
            Picker("Period", selection: $selection) {
                ForEach(TimeRange.allCases) { range in
                    Text(range.title).tag(range)
                }
            }
        } label: {
            Label(selection.title, systemImage: "calendar")
        }
    }
}
