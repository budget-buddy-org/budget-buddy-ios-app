import SwiftUI

/// On-page period navigator shown at the top of the Dashboard.
///
/// Makes the active period unmistakable — a prominent, centered title flanked by
/// previous/next chevrons — instead of hiding it inside a toolbar menu. The title
/// is itself a `Menu` (reusing ``TimeRangeMenuItems``) for jumping to a preset
/// range or a specific month. The chevrons are shown only when the selection is a
/// single month; multi-month presets (3M/6M/Year/All) collapse to just the title.
///
/// Rendered in a single `GlassEffectContainer` so the chevrons and title share one
/// Liquid Glass sampling region (glass cannot sample other glass). Pair it with a
/// swipe gesture in the host view — the chevron callbacks and the gesture should
/// drive the same `goToPreviousMonth` / `goToNextMonth` model methods.
public struct MonthNavigatorHeader: View {
    private let title: String
    private let isMonthSelection: Bool
    private let canGoToPrevious: Bool
    private let canGoToNext: Bool
    private let onPrevious: () -> Void
    private let onNext: () -> Void
    private let menuAccessibilityIdentifier: String
    private let previousAccessibilityIdentifier: String
    private let nextAccessibilityIdentifier: String

    @Binding private var selection: TimeRange
    @Binding private var customMonth: Date?
    @Binding private var isPickingMonth: Bool

    public init(
        title: String,
        isMonthSelection: Bool,
        canGoToPrevious: Bool,
        canGoToNext: Bool,
        selection: Binding<TimeRange>,
        customMonth: Binding<Date?>,
        isPickingMonth: Binding<Bool>,
        menuAccessibilityIdentifier: String = "",
        previousAccessibilityIdentifier: String = "",
        nextAccessibilityIdentifier: String = "",
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void
    ) {
        self.title = title
        self.isMonthSelection = isMonthSelection
        self.canGoToPrevious = canGoToPrevious
        self.canGoToNext = canGoToNext
        _selection = selection
        _customMonth = customMonth
        _isPickingMonth = isPickingMonth
        self.menuAccessibilityIdentifier = menuAccessibilityIdentifier
        self.previousAccessibilityIdentifier = previousAccessibilityIdentifier
        self.nextAccessibilityIdentifier = nextAccessibilityIdentifier
        self.onPrevious = onPrevious
        self.onNext = onNext
    }

    public var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                if isMonthSelection {
                    chevron(
                        systemName: "chevron.left",
                        label: "Previous month",
                        identifier: previousAccessibilityIdentifier,
                        enabled: canGoToPrevious,
                        action: onPrevious
                    )
                }

                periodMenu

                if isMonthSelection {
                    chevron(
                        systemName: "chevron.right",
                        label: "Next month",
                        identifier: nextAccessibilityIdentifier,
                        enabled: canGoToNext,
                        action: onNext
                    )
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private var periodMenu: some View {
        Menu {
            TimeRangeMenuItems(
                selection: $selection,
                customMonth: $customMonth,
                isPickingMonth: $isPickingMonth
            )
        } label: {
            HStack(spacing: 6) {
                Text(title)
                    .font(.headline)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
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
        .accessibilityValue(title)
        .accessibilityHint("Opens the period picker")
        // VoiceOver: swipe up/down to step months without hunting for the chevrons.
        .modifier(MonthAdjustableAction(
            isEnabled: isMonthSelection,
            canIncrement: canGoToNext,
            canDecrement: canGoToPrevious,
            onIncrement: onNext,
            onDecrement: onPrevious
        ))
    }

    private func chevron(
        systemName: String,
        label: String,
        identifier: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.headline)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

/// Adds an accessibility adjustable action (VoiceOver swipe up/down) that steps
/// months, applied only when a single month is selected.
private struct MonthAdjustableAction: ViewModifier {
    let isEnabled: Bool
    let canIncrement: Bool
    let canDecrement: Bool
    let onIncrement: () -> Void
    let onDecrement: () -> Void

    func body(content: Content) -> some View {
        if isEnabled {
            content.accessibilityAdjustableAction { direction in
                switch direction {
                case .increment where canIncrement: onIncrement()
                case .decrement where canDecrement: onDecrement()
                default: break
                }
            }
        } else {
            content
        }
    }
}
