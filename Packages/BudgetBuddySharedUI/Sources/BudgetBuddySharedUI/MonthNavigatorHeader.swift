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

/// Groups all non-binding inputs for ``MonthNavigatorHeader`` into a single value.
///
/// Build one instance from your model and pass it to
/// ``MonthNavigatorHeader/init(config:selection:customMonth:isPickingMonth:)``.
/// Bindings remain separate because SwiftUI requires them to be passed as
/// `Binding<T>` at the call site.
public struct MonthNavigatorConfig {
    public let months: [NavigatorMonth]
    public let selectedMonthID: Date?
    public let isMonthSelection: Bool
    public let isViewingCurrentMonth: Bool
    public let rangeTitle: String
    public let menuAccessibilityIdentifier: String
    public let chipAccessibilityIdentifier: String
    public let thisMonthAccessibilityIdentifier: String
    public let onSelectMonth: (Date) -> Void
    public let onThisMonth: () -> Void

    public init(
        months: [NavigatorMonth],
        selectedMonthID: Date?,
        isMonthSelection: Bool,
        isViewingCurrentMonth: Bool,
        rangeTitle: String,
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
        self.menuAccessibilityIdentifier = menuAccessibilityIdentifier
        self.chipAccessibilityIdentifier = chipAccessibilityIdentifier
        self.thisMonthAccessibilityIdentifier = thisMonthAccessibilityIdentifier
        self.onSelectMonth = onSelectMonth
        self.onThisMonth = onThisMonth
    }
}

extension MonthNavigatorConfig: Equatable {
    public static func == (lhs: MonthNavigatorConfig, rhs: MonthNavigatorConfig) -> Bool {
        lhs.months == rhs.months
            && lhs.selectedMonthID == rhs.selectedMonthID
            && lhs.isMonthSelection == rhs.isMonthSelection
            && lhs.isViewingCurrentMonth == rhs.isViewingCurrentMonth
            && lhs.rangeTitle == rhs.rangeTitle
            && lhs.menuAccessibilityIdentifier == rhs.menuAccessibilityIdentifier
            && lhs.chipAccessibilityIdentifier == rhs.chipAccessibilityIdentifier
            && lhs.thisMonthAccessibilityIdentifier == rhs.thisMonthAccessibilityIdentifier
        // onSelectMonth and onThisMonth excluded: closures aren't equatable,
        // but they are always logically equivalent for the same model state.
    }
}

/// On-page period navigator shown at the top of the Dashboard and Charts screens.
///
/// **Month-selection mode** — a horizontally scrolling strip of month chips:
/// - Unselected chips are tappable labels; tapping navigates to that month.
/// - The selected chip is a non-interactive Liquid Glass capsule showing the full
///   month name (e.g. "April 2026"). Swipe up/down in VoiceOver to step months.
/// - A leading **calendar icon button** (always visible in this mode) opens the
///   ``TimeRangeMenuItems`` picker for switching to a preset range or a custom month.
/// - A trailing **"This Month" pill** appears whenever the strip is not showing the
///   current month.
///
/// **Range mode** — when a multi-month preset (3M / 6M / Year / All) is active
/// the strip is replaced by a single centred capsule that labels the range and
/// opens the same picker on tap.
///
/// This is a pure view: the host supplies a ``MonthNavigatorConfig`` (pre-formatted,
/// cached) and receives `onSelectMonth` / `onThisMonth` callbacks via that config.
public struct MonthNavigatorHeader: View {
    private let config: MonthNavigatorConfig

    @Binding private var selection: TimeRange
    @Binding private var customMonth: Date?
    @Binding private var isPickingMonth: Bool

    public init(
        config: MonthNavigatorConfig,
        selection: Binding<TimeRange>,
        customMonth: Binding<Date?>,
        isPickingMonth: Binding<Bool>
    ) {
        self.config = config
        _selection = selection
        _customMonth = customMonth
        _isPickingMonth = isPickingMonth
    }

    public var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                // Leading period-picker: separate from the strip so the strip
                // is purely a navigation control with no hidden menu actions.
                if config.isMonthSelection {
                    periodPickerButton
                }

                Group {
                    if config.isMonthSelection {
                        monthStrip
                    } else {
                        rangeCapsule
                    }
                }
                .frame(maxWidth: .infinity)

                if !config.isViewingCurrentMonth {
                    thisMonthButton
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .animation(.snappy, value: config.isViewingCurrentMonth)
    }

    // MARK: - Month strip

    private var scrollTarget: Date? { config.selectedMonthID ?? config.months.last?.id }

    private var monthStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(config.months) { month in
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
            .onChange(of: config.selectedMonthID) { _, _ in
                guard let target = scrollTarget else { return }
                withAnimation(.snappy) { proxy.scrollTo(target, anchor: .center) }
            }
        }
        .frame(height: 44)
    }

    @ViewBuilder
    private func chip(for month: NavigatorMonth) -> some View {
        let isSelected = config.isMonthSelection && month.id == config.selectedMonthID

        if isSelected {
            // Non-interactive: the chip is a position indicator only.
            // Period-switching lives in periodPickerButton. VoiceOver swipe up/down
            // still steps months via accessibilityAdjustableAction.
            Text(month.fullLabel)
                .font(.headline)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .glassEffect(.regular, in: .capsule)
                .accessibilityIdentifier(config.chipAccessibilityIdentifier)
                .accessibilityLabel(month.fullLabel)
                .accessibilityAddTraits(.isSelected)
                .accessibilityAdjustableAction(stepSelection)
        } else {
            Button {
                config.onSelectMonth(month.id)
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
            .accessibilityIdentifier(config.chipAccessibilityIdentifier)
            .accessibilityLabel(month.fullLabel)
        }
    }

    // MARK: - Period picker button

    private var periodPickerButton: some View {
        Menu {
            TimeRangeMenuItems(
                selection: $selection,
                customMonth: $customMonth,
                isPickingMonth: $isPickingMonth
            )
        } label: {
            Image(systemName: "calendar")
                .font(.subheadline.weight(.medium))
                .padding(10)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityIdentifier(config.menuAccessibilityIdentifier)
        .accessibilityLabel("Change period")
    }

    /// VoiceOver swipe up/down steps to the adjacent month within bounds.
    private func stepSelection(_ direction: AccessibilityAdjustmentDirection) {
        guard let selectedMonthID = config.selectedMonthID,
              let index = config.months.firstIndex(where: { $0.id == selectedMonthID })
        else { return }
        switch direction {
        case .increment:
            let next = config.months.index(after: index)
            if next < config.months.count, !config.months[next].isFuture { config.onSelectMonth(config.months[next].id) }
        case .decrement:
            if index > 0 { config.onSelectMonth(config.months[index - 1].id) }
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
                Text(config.rangeTitle)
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
        .accessibilityIdentifier(config.menuAccessibilityIdentifier)
    }

    // MARK: - This Month pill

    private var thisMonthButton: some View {
        Button(action: config.onThisMonth) {
            Text("This Month")
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityIdentifier(config.thisMonthAccessibilityIdentifier)
        .transition(.scale.combined(with: .opacity))
    }
}

// @preconcurrency silences the "crosses into main actor-isolated code" warning that
// arises because View is @MainActor while Equatable.== is nonisolated. SwiftUI always
// evaluates == on the main thread (inside EquatableView), so this is safe in practice.
extension MonthNavigatorHeader: @preconcurrency Equatable {
    public static func == (lhs: MonthNavigatorHeader, rhs: MonthNavigatorHeader) -> Bool {
        lhs.config == rhs.config
            && lhs.selection == rhs.selection
            && lhs.customMonth == rhs.customMonth
            && lhs.isPickingMonth == rhs.isPickingMonth
    }
}
