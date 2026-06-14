import BudgetBuddyShared
import SwiftUI

/// The Revolut-style amount header: a large, dimmed left-hand expression (when an operator is
/// pending) followed by the emphasized running result, prefixed with the currency symbol.
///
/// Purely presentational — it renders a ``MoneyExpression/Display`` and never mutates state.
struct AmountHeaderView: View {
    let expression: MoneyExpression
    let currencySymbol: String
    /// Foreground color for the emphasized amount (e.g. green for income).
    let amountColor: Color
    /// Whether the calculator keypad is the active input (drives the caret).
    let isActive: Bool

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var fontSize: CGFloat = 52

    var body: some View {
        let display = expression.display(locale: locale)
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            // A hidden leading caret balances the trailing one so the amount stays optically
            // centered whether or not the caret is visible.
            caret.hidden()
            label(for: display)
                .lineLimit(1)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.4)
            blinkingCaret
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Amount")
        .accessibilityValue(accessibilityValue(for: display))
        .accessibilityIdentifier(AID.TransactionEditor.amountField)
    }

    private func label(for display: MoneyExpression.Display) -> Text {
        let amount = Text(verbatim: "\(currencySymbol)\(display.amount)")
            .foregroundStyle(display.isPlaceholder ? AnyShapeStyle(.tertiary) : AnyShapeStyle(amountColor))
        let combined: Text
        if let expression = display.expression {
            // Dimmed "a+b=" then emphasized "<symbol><result>".
            let prefix = Text(verbatim: "\(expression)=").foregroundStyle(.secondary)
            combined = Text("\(prefix)\(amount)")
        } else {
            combined = amount
        }
        return combined.font(.system(size: fontSize, weight: .bold, design: .rounded))
    }

    /// The trailing caret. It shows only while the keypad is the active input, and blinks with the
    /// system text-cursor cadence — a solid hold followed by a quick fade — rather than the
    /// continuous pulse of a `repeatForever` animation. `phaseAnimator` drives the loop natively, so
    /// there's no manual timer to keep in sync. Reduce Motion holds the caret steady.
    @ViewBuilder
    private var blinkingCaret: some View {
        if isActive {
            if reduceMotion {
                caret
            } else {
                caret.phaseAnimator([true, false]) { view, visible in
                    view.opacity(visible ? 1 : 0)
                } animation: { visible in
                    // Branch on the phase so each side holds before a quick fade — and hold the
                    // visible state a touch longer than the hidden one, like the native caret which
                    // sits on noticeably longer than off.
                    visible
                        ? .easeInOut(duration: 0.15).delay(0.35)   // hold blank, then fade in
                        : .easeInOut(duration: 0.15).delay(0.5)    // hold solid, then fade out
                }
            }
        } else {
            caret.hidden()
        }
    }

    private var caret: some View {
        Capsule()
            .fill(.tint)
            .frame(width: 2, height: fontSize * 0.7)
            .accessibilityHidden(true)
    }

    private func accessibilityValue(for display: MoneyExpression.Display) -> String {
        if let expression = display.expression {
            return "\(expression) equals \(currencySymbol)\(display.amount)"
        }
        return "\(currencySymbol)\(display.amount)"
    }
}

/// A Revolut-style on-screen calculator keypad: a row of arithmetic operators above a 3×4 grid
/// of digits, decimal separator, and backspace. Drives a bound ``MoneyExpression`` so amount
/// entry supports inline math (e.g. `25 + 5 = 30`) without the system keyboard.
struct CalculatorKeypad: View {
    @Binding var expression: MoneyExpression
    @Environment(\.locale) private var locale

    /// Operator/equals/backspace glyph size and the operator-row height, scaled together with
    /// Dynamic Type so the keys grow with the user's text size instead of staying fixed.
    @ScaledMetric(relativeTo: .title3) private var operatorGlyphSize: CGFloat = 24
    @ScaledMetric(relativeTo: .title3) private var operatorRowHeight: CGFloat = 46

    private var decimalSeparator: String { locale.decimalSeparator ?? "." }

    var body: some View {
        VStack(spacing: 10) {
            operatorRow
            digitGrid
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .sensoryFeedback(.selection, trigger: expression)
    }

    private var operatorRow: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                ForEach(MoneyExpression.Operator.allCases, id: \.self) { op in
                    operatorButton(op)
                }
                Button {
                    expression.evaluate()
                } label: {
                    operatorKeyLabel("=")
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .accessibilityLabel("Equals")
                .accessibilityIdentifier(AID.TransactionEditor.keyEquals)
            }
        }
    }

    private func operatorButton(_ op: MoneyExpression.Operator) -> some View {
        Button {
            expression.inputOperator(op)
        } label: {
            operatorKeyLabel(op.rawValue)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityLabel(accessibilityLabel(for: op))
        .accessibilityIdentifier(AID.TransactionEditor.key(operatorName(op)))
    }

    /// A centered glyph for an operator/equals key, sized to fill the glass capsule.
    private func operatorKeyLabel(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.system(size: operatorGlyphSize, weight: .medium, design: .rounded))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .frame(height: operatorRowHeight)
            .contentShape(.capsule)
    }

    private var digitGrid: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow {
                digit(1); digit(2); digit(3)
            }
            GridRow {
                digit(4); digit(5); digit(6)
            }
            GridRow {
                digit(7); digit(8); digit(9)
            }
            GridRow {
                decimalButton
                digit(0)
                backspaceButton
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func digit(_ value: Int) -> some View {
        Button {
            expression.inputDigit(value)
        } label: {
            KeyLabel(text: String(value))
        }
        .buttonStyle(DigitKeyStyle())
        .accessibilityIdentifier(AID.TransactionEditor.key(String(value)))
    }

    private var decimalButton: some View {
        Button {
            expression.inputDecimalSeparator()
        } label: {
            KeyLabel(text: decimalSeparator)
        }
        .buttonStyle(DigitKeyStyle())
        .accessibilityLabel("Decimal separator")
        .accessibilityIdentifier(AID.TransactionEditor.keyDecimal)
    }

    private var backspaceButton: some View {
        Button {
            expression.backspace()
        } label: {
            Image(systemName: "delete.left")
                .font(.system(size: operatorGlyphSize, weight: .regular))
                .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(DigitKeyStyle())
        .accessibilityLabel("Delete")
        .accessibilityIdentifier(AID.TransactionEditor.keyBackspace)
    }

    private func accessibilityLabel(for op: MoneyExpression.Operator) -> String {
        switch op {
        case .add: "Add"
        case .subtract: "Subtract"
        case .multiply: "Multiply"
        case .divide: "Divide"
        }
    }

    private func operatorName(_ op: MoneyExpression.Operator) -> String {
        switch op {
        case .add: "add"
        case .subtract: "subtract"
        case .multiply: "multiply"
        case .divide: "divide"
        }
    }
}

// MARK: - Key styling

/// Shared label for keypad keys: a centered glyph filling the available cell with a tappable
/// hit area.
private struct KeyLabel: View {
    let text: String

    /// Digit/decimal glyph size, scaled with Dynamic Type. The keys fill flexible-height
    /// grid cells, so the glyph can grow without clipping.
    @ScaledMetric(relativeTo: .title2) private var glyphSize: CGFloat = 28

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: glyphSize, weight: .regular, design: .rounded))
            .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity)
            .contentShape(.rect)
    }
}

/// Plain digit keys: no fill, subtle press dim — keeps the dense grid calm (matching Revolut).
private struct DigitKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.primary)
            .opacity(configuration.isPressed ? 0.4 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

#Preview {
    @Previewable @State var expression = MoneyExpression()
    VStack {
        AmountHeaderView(
            expression: expression,
            currencySymbol: "€",
            amountColor: .primary,
            isActive: true
        )
        .padding(.vertical, 40)
        Spacer()
        CalculatorKeypad(expression: $expression)
    }
}
