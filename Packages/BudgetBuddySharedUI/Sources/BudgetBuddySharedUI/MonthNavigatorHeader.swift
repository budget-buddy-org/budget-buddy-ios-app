import SwiftUI

/// A single month shown in the navigator strip, with its labels pre-formatted.
///
/// Date formatting is comparatively expensive, so the host builds (and caches)
/// these once when the visible window changes rather than reformatting on every
/// `body` pass. `isFuture` is baked in for the same reason; only "is this the
/// selected month" is decided at render time (a cheap `id` comparison).
public struct NavigatorMonth: Identifiable, Hashable, Sendable {
    /// Start-of-month date; also the scroll identity.
    public let id: Date
    /// Compact label for an unselected chip, e.g. "Jun".
    public let shortLabel: String
    /// Full label for the selected chip / accessibility, e.g. "June 2026".
    public let fullLabel: String
    /// Whether the month is in the future (dimmed and unselectable in the strip).
    public let isFuture: Bool

    public init(id: Date, shortLabel: String, fullLabel: String, isFuture: Bool) {
        self.id = id
        self.shortLabel = shortLabel
        self.fullLabel = fullLabel
        self.isFuture = isFuture
    }
}

/// On-page period navigator shown at the top of the Dashboard.
///
/// A horizontally scrolling **month strip** whose selected chip is emphasised as
/// a Liquid Glass capsule and centred automatically. Tapping a neighbouring month
/// selects it; tapping the selected chip opens a `Menu` (reusing
/// ``TimeRangeMenuItems``) for preset ranges or a specific month. Future months
/// are dimmed and disabled. A "This Month" pill appears whenever the navigator is
/// off the current month.
///
/// When a multi-month preset range (3M/6M/Year/All) is active the strip is
/// replaced by a single centred range capsule — the same `Menu` — since a month
/// strip can't express a range.
///
/// This is a pure view: the host supplies the (pre-formatted, cached) month list
/// and current selection and receives `onSelectMonth` / `onThisMonth` callbacks.
public struct MonthNavigatorHeader: View {
    private let months: [NavigatorMonth]
    private let selectedMonthID: Date?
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
        months: [NavigatorMonth],
        selectedMonthID: Date?,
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
        self.selectedMonthID = selectedMonthID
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

    private var scrollTarget: Date? { selectedMonthID ?? months.last?.id }

    private var monthStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(months) { month in
                        chip(for: month).id(month.id)
                    }
                }
                .padding(.horizontal, 4)
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            .onAppear {
                if let target = scrollTarget { proxy.scrollTo(target, anchor: .center) }
            }
            .onChange(of: selectedMonthID) { _, _ in
                guard let target = scrollTarget else { return }
                withAnimation(.snappy) { proxy.scrollTo(target, anchor: .center) }
            }
        }
        .frame(height: 44)
    }

    @ViewBuilder
    private func chip(for month: NavigatorMonth) -> some View {
        let isSelected = isMonthSelection && month.id == selectedMonthID

        if isSelected {
            Menu {
                TimeRangeMenuItems(
                    selection: $selection,
                    customMonth: $customMonth,
                    isPickingMonth: $isPickingMonth
                )
            } label: {
                HStack(spacing: 6) {
                    Text(month.fullLabel)
                        .font(.headline)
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
            .accessibilityLabel(month.fullLabel)
            .accessibilityHint("Opens the period picker")
            .accessibilityAdjustableAction(stepSelection)
        } else {
            Button {
                onSelectMonth(month.id)
            } label: {
                Text(month.shortLabel)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(month.isFuture ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .disabled(month.isFuture)
            .accessibilityIdentifier(chipAccessibilityIdentifier)
            .accessibilityLabel(month.fullLabel)
        }
    }

    /// VoiceOver swipe up/down steps to the adjacent month within bounds.
    private func stepSelection(_ direction: AccessibilityAdjustmentDirection) {
        guard let selectedMonthID,
              let index = months.firstIndex(where: { $0.id == selectedMonthID })
        else { return }
        switch direction {
        case .increment:
            let next = months.index(after: index)
            if next < months.count, !months[next].isFuture { onSelectMonth(months[next].id) }
        case .decrement:
            if index > 0 { onSelectMonth(months[index - 1].id) }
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
