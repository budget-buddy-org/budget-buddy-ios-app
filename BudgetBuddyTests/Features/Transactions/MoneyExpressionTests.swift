import BudgetBuddyShared
import Foundation
import Testing

@Suite("MoneyExpression")
struct MoneyExpressionTests {

    /// Fixed period-separator, no-grouping locale so display assertions are deterministic
    /// regardless of the host region.
    private static let posix = Locale(identifier: "en_US_POSIX")

    // MARK: - Empty state

    @Test("starts empty with a placeholder zero")
    func startsEmpty() {
        let expression = MoneyExpression()
        #expect(expression.isEmpty)
        #expect(expression.minorUnits == nil)
        let display = expression.display(locale: Self.posix)
        #expect(display.amount == "0")
        #expect(display.isPlaceholder)
        #expect(display.expression == nil)
    }

    // MARK: - Digit entry

    @Test("typing digits builds a whole number")
    func typesWholeNumber() {
        var expression = MoneyExpression()
        expression.inputDigit(2)
        expression.inputDigit(5)
        #expect(expression.minorUnits == 2500)
        let display = expression.display(locale: Self.posix)
        #expect(display.amount == "25")
        #expect(!display.isPlaceholder)
    }

    @Test("a leading zero is replaced by the next digit")
    func collapsesLeadingZero() {
        var expression = MoneyExpression()
        expression.inputDigit(0)
        expression.inputDigit(5)
        #expect(expression.display(locale: Self.posix).amount == "5")
        #expect(expression.minorUnits == 500)
    }

    @Test("groups the integer part for display")
    func groupsIntegerPart() {
        var expression = MoneyExpression()
        for digit in [1, 2, 3, 4] { expression.inputDigit(digit) }
        let usGrouped = expression.display(locale: Locale(identifier: "en_US"))
        #expect(usGrouped.amount == "1,234")
        #expect(expression.minorUnits == 123_400)
    }

    // MARK: - Decimal entry

    @Test("decimal separator with no leading digit yields 0.")
    func decimalWithoutLeadingDigit() {
        var expression = MoneyExpression()
        expression.inputDecimalSeparator()
        expression.inputDigit(5)
        #expect(expression.display(locale: Self.posix).amount == "0.5")
        #expect(expression.minorUnits == 50)
    }

    @Test("preserves a trailing separator while typing")
    func preservesTrailingSeparator() {
        var expression = MoneyExpression()
        expression.inputDigit(1)
        expression.inputDigit(2)
        expression.inputDecimalSeparator()
        #expect(expression.display(locale: Self.posix).amount == "12.")
        #expect(expression.minorUnits == 1200)
    }

    @Test("caps fraction digits at the currency limit")
    func capsFractionDigits() {
        var expression = MoneyExpression()
        expression.inputDigit(1)
        expression.inputDecimalSeparator()
        expression.inputDigit(2)
        expression.inputDigit(3)
        expression.inputDigit(4) // ignored — 2-decimal limit
        #expect(expression.display(locale: Self.posix).amount == "1.23")
        #expect(expression.minorUnits == 123)
    }

    @Test("ignores a second decimal separator")
    func ignoresSecondSeparator() {
        var expression = MoneyExpression()
        expression.inputDigit(1)
        expression.inputDecimalSeparator()
        expression.inputDecimalSeparator()
        expression.inputDigit(5)
        #expect(expression.display(locale: Self.posix).amount == "1.5")
    }

    // MARK: - Arithmetic

    @Test("adds two operands with a live preview")
    func addsOperands() {
        var expression = MoneyExpression()
        expression.inputDigit(2)
        expression.inputDigit(5)
        expression.inputOperator(.add)
        let pending = expression.display(locale: Self.posix)
        #expect(pending.expression == "25+")
        #expect(pending.amount == "25") // running result before rhs typed

        expression.inputDigit(5)
        let live = expression.display(locale: Self.posix)
        #expect(live.expression == "25+5")
        #expect(live.amount == "30")
        #expect(expression.minorUnits == 3000)
    }

    @Test("evaluates the four operators", arguments: [
        (MoneyExpression.Operator.add, Int64(3000)),
        (.subtract, 2000),
        (.multiply, 12500),
        (.divide, 500)
    ])
    func evaluatesOperators(op: MoneyExpression.Operator, expected: Int64) {
        var expression = MoneyExpression()
        expression.inputDigit(2)
        expression.inputDigit(5)
        expression.inputOperator(op)
        expression.inputDigit(5)
        #expect(expression.minorUnits == expected)
    }

    @Test("chains operators left-to-right (no precedence)")
    func chainsLeftToRight() {
        var expression = MoneyExpression()
        expression.inputDigit(2)
        expression.inputOperator(.add)
        expression.inputDigit(3)
        expression.inputOperator(.multiply) // folds 2+3 = 5 first
        expression.inputDigit(4)
        #expect(expression.minorUnits == 2000) // (2+3)*4 = 20, not 2+(3*4)=14
    }

    @Test("equals commits the result as a fresh operand")
    func equalsCommitsResult() {
        var expression = MoneyExpression()
        expression.inputDigit(2)
        expression.inputDigit(5)
        expression.inputOperator(.add)
        expression.inputDigit(5)
        expression.evaluate()
        let result = expression.display(locale: Self.posix)
        #expect(result.expression == nil)
        #expect(result.amount == "30")
        #expect(expression.minorUnits == 3000)
    }

    @Test("equals with no pending operator is a no-op and keeps the entry editable")
    func equalsWithoutOperatorKeepsEntry() {
        var expression = MoneyExpression()
        expression.inputDigit(2)
        expression.inputDigit(5)
        expression.evaluate() // nothing pending — must not start a fresh entry
        expression.inputDigit(3)
        #expect(expression.display(locale: Self.posix).amount == "253")
        #expect(expression.minorUnits == 25300)
    }

    @Test("a negative result passes through (for the editor to reject)")
    func negativeResultPassesThrough() {
        var expression = MoneyExpression()
        expression.inputDigit(5)
        expression.inputOperator(.subtract)
        expression.inputDigit(1)
        expression.inputDigit(0)
        expression.evaluate()
        #expect(expression.minorUnits == -500)
    }

    @Test("typing after equals starts a new number")
    func typingAfterEqualsStartsFresh() {
        var expression = MoneyExpression()
        expression.inputDigit(5)
        expression.inputOperator(.add)
        expression.inputDigit(5)
        expression.evaluate() // 10
        expression.inputDigit(7)
        #expect(expression.display(locale: Self.posix).amount == "7")
        #expect(expression.minorUnits == 700)
    }

    @Test("division by zero is a no-op, keeping the left operand")
    func divisionByZero() {
        var expression = MoneyExpression()
        expression.inputDigit(8)
        expression.inputOperator(.divide)
        expression.inputDigit(0)
        #expect(expression.minorUnits == 800)
    }

    @Test("rounds division results to the currency's fraction-digit limit")
    func roundsDivision() {
        var expression = MoneyExpression()
        expression.inputDigit(1)
        expression.inputDigit(0)
        expression.inputOperator(.divide)
        expression.inputDigit(3)
        #expect(expression.minorUnits == 333) // 10/3 = 3.33
    }

    @Test("pressing an operator first treats the left operand as zero")
    func operatorFirst() {
        var expression = MoneyExpression()
        expression.inputOperator(.add)
        expression.inputDigit(5)
        #expect(expression.minorUnits == 500)
    }

    @Test("a later operator replaces a dangling one")
    func replacesDanglingOperator() {
        var expression = MoneyExpression()
        expression.inputDigit(5)
        expression.inputOperator(.add)
        expression.inputOperator(.multiply)
        expression.inputDigit(3)
        #expect(expression.minorUnits == 1500) // 5 * 3
    }

    // MARK: - Backspace & clear

    @Test("backspace removes the last typed digit")
    func backspaceRemovesDigit() {
        var expression = MoneyExpression()
        expression.inputDigit(1)
        expression.inputDigit(2)
        expression.inputDigit(3)
        expression.backspace()
        #expect(expression.display(locale: Self.posix).amount == "12")
        #expect(expression.minorUnits == 1200)
    }

    @Test("backspace on a dangling operator restores the operand for editing")
    func backspaceRemovesOperator() {
        var expression = MoneyExpression()
        expression.inputDigit(2)
        expression.inputDigit(5)
        expression.inputOperator(.add)
        expression.backspace()
        let display = expression.display(locale: Self.posix)
        #expect(display.expression == nil)
        #expect(display.amount == "25")
        // The operand is editable again.
        expression.inputDigit(0)
        #expect(expression.display(locale: Self.posix).amount == "250")
    }

    @Test("clear resets to the empty state, preserving fractionDigits")
    func clearResets() {
        var expression = MoneyExpression(fractionDigits: 3)
        expression.inputDigit(9)
        expression.inputOperator(.multiply)
        expression.inputDigit(9)
        expression.clear()
        #expect(expression.isEmpty)
        #expect(expression.minorUnits == nil)
        #expect(expression.activeOperator == nil)
        #expect(expression.fractionDigits == 3)
    }

    // MARK: - Active operator

    @Test("active operator tracks the pending operation for keypad highlighting")
    func activeOperatorTracksPending() {
        var expression = MoneyExpression()
        #expect(expression.activeOperator == nil)

        expression.inputDigit(5)
        #expect(expression.activeOperator == nil)

        expression.inputOperator(.add)
        #expect(expression.activeOperator == .add)

        // Still pending while the right-hand operand is typed.
        expression.inputDigit(3)
        #expect(expression.activeOperator == .add)

        // Chaining folds the result and swaps in the new operator.
        expression.inputOperator(.multiply)
        #expect(expression.activeOperator == .multiply)

        // Evaluating clears the pending operator.
        expression.evaluate()
        #expect(expression.activeOperator == nil)
    }

    // MARK: - Seeding from minor units

    @Test("seeds a whole-number amount from minor units")
    func seedsWholeNumber() {
        let expression = MoneyExpression(minorUnits: 4200)
        #expect(expression.display(locale: Self.posix).amount == "42")
        #expect(expression.minorUnits == 4200)
    }

    @Test("seeds a fractional amount from minor units")
    func seedsFraction() {
        let expression = MoneyExpression(minorUnits: 1599)
        #expect(expression.display(locale: Self.posix).amount == "15.99")
        #expect(expression.minorUnits == 1599)
    }

    @Test("seeds the empty state from nil or zero", arguments: [nil, Int64(0)])
    func seedsEmpty(minorUnits: Int64?) {
        let expression = MoneyExpression(minorUnits: minorUnits)
        #expect(expression.isEmpty)
        #expect(expression.display(locale: Self.posix).isPlaceholder)
    }

    // MARK: - Locale

    @Test("uses the locale decimal separator in the display")
    func localeSeparator() {
        var expression = MoneyExpression()
        expression.inputDigit(1)
        expression.inputDecimalSeparator()
        expression.inputDigit(5)
        let german = expression.display(locale: Locale(identifier: "de_DE"))
        #expect(german.amount == "1,5")
    }

    // MARK: - Per-currency scaling

    @Test("zero-decimal currency (JPY): decimal input is disabled and minor units equal the whole number")
    func zeroDecimalCurrency() {
        var expression = MoneyExpression(fractionDigits: 0)
        expression.inputDigit(5)
        expression.inputDigit(0)
        expression.inputDigit(0)
        #expect(expression.minorUnits == 500)
        #expect(!expression.allowsDecimalInput)
    }

    @Test("zero-decimal currency ignores decimal separator input")
    func zeroDecimalIgnoresSeparator() {
        var expression = MoneyExpression(fractionDigits: 0)
        expression.inputDigit(5)
        expression.inputDecimalSeparator()
        expression.inputDigit(0)
        #expect(expression.display(locale: Self.posix).amount == "50")
        #expect(expression.minorUnits == 50)
    }

    @Test("three-decimal currency (KWD): allows 3 fraction digits, minor units multiply by 1000")
    func threeDecimalCurrency() {
        var expression = MoneyExpression(fractionDigits: 3)
        expression.inputDigit(5)
        expression.inputDecimalSeparator()
        expression.inputDigit(2)
        expression.inputDigit(5)
        expression.inputDigit(0)
        #expect(expression.display(locale: Self.posix).amount == "5.250")
        #expect(expression.minorUnits == 5250)
        #expect(expression.allowsDecimalInput)
    }

    @Test("three-decimal currency caps at 3 fraction digits")
    func threeDecimalCurrencyCaps() {
        var expression = MoneyExpression(fractionDigits: 3)
        expression.inputDigit(1)
        expression.inputDecimalSeparator()
        expression.inputDigit(2)
        expression.inputDigit(3)
        expression.inputDigit(4)
        expression.inputDigit(5) // ignored
        #expect(expression.display(locale: Self.posix).amount == "1.234")
        #expect(expression.minorUnits == 1234)
    }

    @Test("seeds zero-decimal from minor units")
    func seedsZeroDecimal() {
        let expression = MoneyExpression(minorUnits: 500, fractionDigits: 0)
        #expect(expression.display(locale: Self.posix).amount == "500")
        #expect(expression.minorUnits == 500)
    }

    @Test("seeds three-decimal from minor units")
    func seedsThreeDecimal() {
        let expression = MoneyExpression(minorUnits: 5250, fractionDigits: 3)
        #expect(expression.display(locale: Self.posix).amount == "5.25")
        #expect(expression.minorUnits == 5250)
    }

    @Test("converting to zero-decimal preserves the displayed value")
    func convertingToZeroDecimal() {
        // 500 USD (minorUnits=50000, fractionDigits=2) → converting to JPY → minorUnits=500
        let usd = MoneyExpression(minorUnits: 50000, fractionDigits: 2)
        #expect(usd.display(locale: Self.posix).amount == "500")
        let jpy = usd.converting(to: 0)
        #expect(jpy.display(locale: Self.posix).amount == "500")
        #expect(jpy.minorUnits == 500)
        #expect(jpy.fractionDigits == 0)
    }

    @Test("converting empty expression preserves emptiness")
    func convertingEmptyExpression() {
        let empty = MoneyExpression(fractionDigits: 2)
        let converted = empty.converting(to: 0)
        #expect(converted.isEmpty)
        #expect(converted.fractionDigits == 0)
    }
}
