import SwiftUI

/// On-page period navigator shown at the top of the Dashboard.
///
/// Makes the active period unmistakable and scrubbing between months a
/// first-class, spatial action: a horizontally scrolling **month strip** whose
/// selected chip is emphasised as a Liquid Glass capsule and centred
/// automatically. Tapping a neighbouring month selects it; tapping the selected
/// chip opens a `Menu` (reusing ``TimeRangeMenuItems``) for preset ranges or a
/// specific month. Future months are dimmed and disabled. A "This Month" pill
/// appears whenever the navigator is off the current month.
///
/// When a multi-month preset range (3M/6M/Year/All) is active the strip is
/// replaced by a single centred range capsule — the same `Menu` — since a month
/// strip can't express a range.
///
/// This is a pure view: the host supplies the month list and current selection
/// and receives `onSelectMonth` / `onThisMonth` callbacks.
public struct MonthNavigatorHeader: View {
    private let months: [Date]
    private let selectedMonth: Date?
    private let currentMonth: Date
    private let isMonthSelection: Bool
    private let isViewingCurrentMonth: Bool
    private let rangeTitle: String
    private let onSelectMonth: (Date) -> Void
    private let onThisMonth: () -> Void
    private let menuAccessibilityIdentifier: String
    private let chipAccessibilityIdentifier: String
    private let thisMonthAccessibilityIdentifier: String

    @Binding private var selection: TimeRange
    @Binding private var customMonth: Date?
    @Binding private var isPickingMonth: Bool

    public init(
        months: [Date],
        selectedMonth: Date?,
        currentMonth: Date,
        isMonthSelection: Bool,
        isViewingCurrentMonth: Bool,
        rangeTitle: String,
        selection: Binding<TimeRange>,
        customMonth: Binding<Date?>,
        isPickingMonth: Binding<Bool>,
        menuAccessibilityIdentifier: String = "",
        chipAccessibilityIdentifier: String = "",
        thisMonthAccessibilityIdentifier: String = "",
        onSelectMonth: @escaping (Date) -> Void,
        onThisMonth: @escaping () -> Void
    ) {
        self.months = months
        self.selectedMonth = selectedMonth
        self.currentMonth = currentMonth
        self.isMonthSelection = isMonthSelection
        self.isViewingCurrentMonth = isViewingCurrentMonth
        self.rangeTitle = rangeTitle
        _selection = selection
        _customMonth = customMonth
        _isPickingMonth = isPickingMonth
        self.menuAccessibilityIdentifier = menuAccessibilityIdentifier
        self.chipAccessibilityIdentifier = chipAccessibilityIdentifier
        self.thisMonthAccessibilityIdentifier = thisMonthAccessibilityIdentifier
        self.onSelectMonth = onSelectMonth
        self.onThisMonth = onThisMonth
    }

    public var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                Group {
                    if isMonthSelection {
                        monthStrip
                    } else {
                        rangeCapsule
                    }
                }
                .frame(maxWidth: .infinity)

                if !isViewingCurrentMonth {
                    thisMonthButton
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .animation(.snappy, value: isViewingCurrentMonth)
    }

    // MARK: - Month strip

    private var scrollTarget: Date { selectedMonth ?? currentMonth }

    private var monthStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(months, id: \.self) { month in
                        chip(for: month).id(month)
                    }
                }
                .padding(.horizontal, 4)
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            .onAppear { proxy.scrollTo(scrollTarget, anchor: .center) }
            .onChange(of: selectedMonth) { _, _ in
                withAnimation(.snappy) { proxy.scrollTo(scrollTarget, anchor: .center) }
            }
        }
        .frame(height: 44)
    }

    @ViewBuilder
    private func chip(for month: Date) -> some View {
        let isSelected = isMonthSelection && month == selectedMonth
        let isFuture = month > currentMonth

        if isSelected {
            Menu {
                TimeRangeMenuItems(
                    selection: $selection,
                    customMonth: $customMonth,
                    isPickingMonth: $isPickingMonth
                )
            } label: {
                HStack(spacing: 6) {
                    Text(month.formatted(.dateTime.month(.wide).year()))
                        .font(.headline)
                        .contentTransition(.numericText())
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .capsule)
            .accessibilityIdentifier(menuAccessibilityIdentifier)
            .accessibilityLabel(month.formatted(.dateTime.month(.wide).year()))
            .accessibilityHint("Opens the period picker")
            .accessibilityAdjustableAction(stepSelection)
        } else {
            Button {
                onSelectMonth(month)
            } label: {
                Text(month.formatted(.dateTime.month(.abbreviated)))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(isFuture ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .disabled(isFuture)
            .accessibilityIdentifier(chipAccessibilityIdentifier)
            .accessibilityLabel(month.formatted(.dateTime.month(.wide).year()))
        }
    }

    /// VoiceOver swipe up/down steps to the adjacent month within bounds.
    private func stepSelection(_ direction: AccessibilityAdjustmentDirection) {
        guard let selected = selectedMonth, let index = months.firstIndex(of: selected) else { return }
        switch direction {
        case .increment:
            let next = months.index(after: index)
            if next < months.count, months[next] <= currentMonth { onSelectMonth(months[next]) }
        case .decrement:
            if index > 0 { onSelectMonth(months[index - 1]) }
        @unknown default:
            break
        }
    }

    // MARK: - Range capsule (preset mode)

    private var rangeCapsule: some View {
        Menu {
            TimeRangeMenuItems(
                selection: $selection,
                customMonth: $customMonth,
                isPickingMonth: $isPickingMonth
            )
        } label: {
            HStack(spacing: 6) {
                Text(rangeTitle)
                    .font(.headline)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityIdentifier(menuAccessibilityIdentifier)
    }

    // MARK: - This Month pill

    private var thisMonthButton: some View {
        Button(action: onThisMonth) {
            Text("This Month")
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityIdentifier(thisMonthAccessibilityIdentifier)
        .transition(.scale.combined(with: .opacity))
    }
}
