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

    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .largeTitle) private var fontSize: Double = 52

    var body: some View {
        let display = expression.display(locale: locale)
        // No text caret: the amount is a calculator-driven readout, not a TextField, so a
        // blinking cursor reads as non-native. The active keypad already signals where input goes.
        label(for: display)
            .lineLimit(1)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.4)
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
    @ScaledMetric(relativeTo: .title3) private var operatorGlyphSize: Double = 24
    // Kept as CGFloat: it feeds `.frame(height:)`, whose optional parameter doesn't accept the
    // implicit Double→CGFloat bridge.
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
        .sensoryFeedback(trigger: expression) { old, new in
            // A firmer tick when the amount is emptied (long-press clear, or deleting the last
            // digit); the lighter selection tick for every other keystroke.
            (!old.isEmpty && new.isEmpty) ? .impact(flexibility: .rigid) : .selection
        }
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
            // Smoothly move the accent highlight as the pending operator changes.
            .animation(.snappy(duration: 0.2), value: expression.activeOperator)
        }
    }

    private func operatorButton(_ op: MoneyExpression.Operator) -> some View {
        let isActive = op == expression.activeOperator
        return Button {
            expression.inputOperator(op)
        } label: {
            operatorKeyLabel(op.rawValue, isActive: isActive)
        }
        .buttonStyle(.plain)
        // The pending operator gets an accent-tinted capsule so the keypad shows which
        // operation is in flight, like a native calculator.
        .glassEffect(
            isActive ? .regular.tint(.accentColor).interactive() : .regular.interactive(),
            in: .capsule
        )
        .accessibilityLabel(accessibilityLabel(for: op))
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier(AID.TransactionEditor.key(operatorName(op)))
    }

    /// A centered glyph for an operator/equals key, sized to fill the glass capsule. When the key
    /// is the pending operator its glyph turns white for contrast against the accent fill.
    private func operatorKeyLabel(_ text: String, isActive: Bool = false) -> some View {
        Text(verbatim: text)
            .font(.system(size: operatorGlyphSize, weight: .medium, design: .rounded))
            .foregroundStyle(isActive ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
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
        .disabled(!expression.allowsDecimalInput)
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
        // Touch and hold clears the whole amount, like a keypad's delete key. A quick tap still
        // deletes one character via the button action; on a hold, `clear()` empties the
        // expression first, so the trailing tap (if any) no-ops on the now-empty value.
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.4).onEnded { _ in
                expression.clear()
            }
        )
        .accessibilityLabel("Delete")
        .accessibilityHint("Touch and hold to clear all")
        // VoiceOver can't hold the key, so expose the clear as a named rotor action.
        .accessibilityAction(named: "Clear All") { expression.clear() }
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
    @ScaledMetric(relativeTo: .title2) private var glyphSize: Double = 28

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
            amountColor: .primary
        )
        .padding(.vertical, 40)
        Spacer()
        CalculatorKeypad(expression: $expression)
    }
}
