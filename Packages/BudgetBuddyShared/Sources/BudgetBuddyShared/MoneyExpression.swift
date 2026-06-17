import Foundation

/// A calculator-style amount entry, modelled after the Revolut transfer keypad: the user
/// types digits and chains arithmetic operators (`+ − × ÷`) that evaluate **left-to-right**
/// (no operator precedence), with a live running result shown as they type.
///
/// The type is a pure, `Sendable` value with no UI dependencies so it can be unit-tested in
/// isolation and held directly in SwiftUI `@State`. The owning view drives it with the keypad
/// callbacks (``inputDigit(_:)``, ``inputOperator(_:)``, etc.) and renders ``display(locale:)``;
/// the committed value is read from ``minorUnits``.
///
/// Internally the in-progress `entry` is stored in a canonical, period-separated, ungrouped
/// form (e.g. `"1234.5"`) so arithmetic is locale-independent; only ``display(locale:)`` and the
/// expression strings apply the user's locale (grouping + decimal separator) for presentation.
public struct MoneyExpression: Equatable, Sendable {

    /// A binary arithmetic operator. Raw values are the glyphs shown on the keypad and in the
    /// expression preview (note: subtract uses the minus sign `−`, multiply the times sign `×`).
    public enum Operator: String, Sendable, CaseIterable, Equatable {
        case add = "+"
        case subtract = "−"
        case multiply = "×"
        case divide = "÷"
    }

    /// What the amount header should render: an optional dimmed left-hand expression
    /// (e.g. `"25+5"`), the emphasized running `amount` (e.g. `"30"`), and whether the amount is
    /// merely the empty-state placeholder (`"0"`) versus real input.
    public struct Display: Equatable, Sendable {
        /// The dimmed left-hand side shown before the `=`, or `nil` when there is no pending
        /// operation (simple entry). Already formatted for the requested locale.
        public let expression: String?
        /// The emphasized running amount, without a currency symbol, formatted for the locale.
        public let amount: String
        /// `true` when nothing has been entered yet and `amount` is the `"0"` placeholder.
        public let isPlaceholder: Bool
    }

    /// ISO 4217 minor-unit decimal places for the active currency (USD/EUR → 2, JPY → 0, KWD → 3).
    /// Controls the fraction-digit cap on entry and the minor-unit scale factor.
    public let fractionDigits: Int

    /// Fixed locale for canonical (machine) parsing/serialization, independent of the user's region.
    private static let canonicalLocale = Locale(identifier: "en_US_POSIX")

    /// Left operand / running accumulator once an operator has been applied.
    private var firstOperand: Decimal?
    /// The operator awaiting a right-hand operand, if any.
    private var pendingOperator: Operator?
    /// The number currently being typed, canonical form (period separator, no grouping). May be
    /// empty (nothing typed yet) or end with a trailing `"."` while a fraction is being entered.
    private var entry: String
    /// Set after `=`: the next digit starts a fresh entry rather than appending to the result.
    private var justEvaluated: Bool

    /// 10^`fractionDigits`: the factor between major-unit display values and API minor units.
    private var scale: Decimal {
        var s: Decimal = 1
        for _ in 0..<fractionDigits { s *= 10 }
        return s
    }

    public init(fractionDigits: Int = 2) {
        self.fractionDigits = fractionDigits
        self.firstOperand = nil
        self.pendingOperator = nil
        self.entry = ""
        self.justEvaluated = false
    }

    /// Seeds the expression from an existing committed amount (edit mode). A `nil` or zero value
    /// produces an empty entry so the editor opens on the `"0"` placeholder.
    public init(minorUnits: Int64?, fractionDigits: Int = 2) {
        self.init(fractionDigits: fractionDigits)
        guard let minorUnits, minorUnits != 0 else { return }
        var s: Decimal = 1
        for _ in 0..<fractionDigits { s *= 10 }
        let value = Decimal(minorUnits) / s
        entry = Self.canonicalString(value)
    }

    // MARK: - Input

    public mutating func inputDigit(_ digit: Int) {
        precondition((0...9).contains(digit), "digit must be 0...9")
        startFreshIfNeeded()
        // Enforce the fraction-digit limit once a decimal separator is present.
        if let dotIndex = entry.firstIndex(of: ".") {
            let fractionCount = entry.distance(from: entry.index(after: dotIndex), to: entry.endIndex)
            if fractionCount >= fractionDigits { return }
        }
        // Collapse a lone leading zero ("0" -> "5"), but keep it for "0." fractions.
        if entry == "0" { entry = "" }
        entry += String(digit)
    }

    public mutating func inputDecimalSeparator() {
        guard fractionDigits > 0 else { return }
        startFreshIfNeeded()
        if entry.isEmpty {
            entry = "0."
        } else if !entry.contains(".") {
            entry += "."
        }
    }

    public mutating func inputOperator(_ op: Operator) {
        justEvaluated = false
        if let pending = pendingOperator, let first = firstOperand, let rhs = currentEntryValue {
            // Chain: fold the completed `first op rhs` into the accumulator, then await the new rhs.
            firstOperand = Self.evaluate(first, pending, rhs, fractionDigits: fractionDigits)
            entry = ""
        } else if let value = currentEntryValue {
            // First operator after typing a number.
            firstOperand = value
            entry = ""
        } else if firstOperand == nil {
            // Operator pressed with nothing entered: start from zero.
            firstOperand = 0
        }
        // (If an operator is already pending with an empty entry, we simply swap it below.)
        pendingOperator = op
    }

    /// Applies the `=` key: collapses any pending operation into a single result that becomes the
    /// new entry. A no-op when there is nothing pending.
    public mutating func evaluate() {
        // No-op when there is nothing pending — crucially *without* setting `justEvaluated`, so a
        // subsequent digit continues the current entry (e.g. "25" then "=" then "3" → "253")
        // rather than wiping it.
        guard let op = pendingOperator, let first = firstOperand else { return }
        let result = currentEntryValue.map { Self.evaluate(first, op, $0, fractionDigits: fractionDigits) } ?? first
        firstOperand = nil
        pendingOperator = nil
        entry = Self.canonicalString(result)
        justEvaluated = true
    }

    public mutating func backspace() {
        justEvaluated = false
        if !entry.isEmpty {
            entry.removeLast()
        } else if pendingOperator != nil {
            // Remove the dangling operator and restore the accumulator as the editable entry.
            pendingOperator = nil
            if let first = firstOperand {
                entry = Self.canonicalString(first)
                firstOperand = nil
            }
        }
    }

    public mutating func clear() {
        self = MoneyExpression(fractionDigits: fractionDigits)
    }

    // MARK: - Output

    /// The committed amount in minor units, or `nil` when nothing has been entered or the
    /// result overflows `Int64`. Negative results (e.g. `5 − 10`) pass through for the editor's
    /// validation to reject.
    public var minorUnits: Int64? {
        if entry.isEmpty && firstOperand == nil { return nil }
        var scaled = resultValue * scale
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        let number = NSDecimalNumber(decimal: rounded)
        guard number.compare(NSDecimalNumber(value: Int64.max)) != .orderedDescending,
              number.compare(NSDecimalNumber(value: Int64.min)) != .orderedAscending
        else { return nil }
        return number.int64Value
    }

    /// `true` when the user has not entered anything yet.
    public var isEmpty: Bool {
        entry.isEmpty && firstOperand == nil && pendingOperator == nil
    }

    /// `true` when the active currency accepts fractional amounts (i.e. `fractionDigits > 0`).
    /// The keypad uses this to disable the decimal separator key for zero-decimal currencies.
    public var allowsDecimalInput: Bool { fractionDigits > 0 }

    /// The operator awaiting a right-hand operand, surfaced so the keypad can highlight the
    /// matching key. `nil` when no operation is pending.
    public var activeOperator: Operator? { pendingOperator }

    /// The live numeric result, accounting for any pending operation.
    public var resultValue: Decimal {
        if let op = pendingOperator, let first = firstOperand {
            if let rhs = currentEntryValue {
                return Self.evaluate(first, op, rhs, fractionDigits: fractionDigits)
            }
            return first
        }
        return currentEntryValue ?? firstOperand ?? 0
    }

    /// Returns a new expression with the same displayed major-unit value but scaled for
    /// `newFractionDigits`. Use when the user switches currencies mid-edit so "500" stays
    /// "500" regardless of whether the new currency is JPY (0-decimal) or KWD (3-decimal).
    public func converting(to newFractionDigits: Int) -> MoneyExpression {
        guard !isEmpty else { return MoneyExpression(fractionDigits: newFractionDigits) }
        var newScale: Decimal = 1
        for _ in 0..<newFractionDigits { newScale *= 10 }
        var scaled = resultValue * newScale
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        let n = NSDecimalNumber(decimal: rounded)
        let fits = n.compare(NSDecimalNumber(value: Int64.max)) != .orderedDescending
                && n.compare(NSDecimalNumber(value: Int64.min)) != .orderedAscending
        let units: Int64? = (fits && rounded != 0) ? n.int64Value : nil
        return MoneyExpression(minorUnits: units, fractionDigits: newFractionDigits)
    }

    /// The render model for the amount header in the given locale.
    public func display(locale: Locale = .current) -> Display {
        if let op = pendingOperator, let first = firstOperand {
            let lhs = Self.grouped(first, locale: locale, fractionDigits: fractionDigits)
            let rhs = entry.isEmpty ? "" : entryFormatted(locale: locale)
            return Display(
                expression: lhs + op.rawValue + rhs,
                amount: Self.grouped(resultValue, locale: locale, fractionDigits: fractionDigits),
                isPlaceholder: false
            )
        }
        if entry.isEmpty && firstOperand == nil {
            return Display(expression: nil, amount: "0", isPlaceholder: true)
        }
        // Simple entry: show the raw entry (preserving a trailing separator / zeros as typed).
        let amount = entry.isEmpty ? Self.grouped(firstOperand ?? 0, locale: locale, fractionDigits: fractionDigits)
                                   : entryFormatted(locale: locale)
        return Display(expression: nil, amount: amount, isPlaceholder: false)
    }

    // MARK: - Private

    private mutating func startFreshIfNeeded() {
        guard justEvaluated else { return }
        firstOperand = nil
        pendingOperator = nil
        entry = ""
        justEvaluated = false
    }

    /// The currently-typed number as a `Decimal`, or `nil` when the entry is empty or only a
    /// bare separator.
    private var currentEntryValue: Decimal? {
        guard !entry.isEmpty else { return nil }
        let trimmed = entry.hasSuffix(".") ? String(entry.dropLast()) : entry
        guard !trimmed.isEmpty else { return nil }
        return Decimal(string: trimmed, locale: Self.canonicalLocale)
    }

    private static func evaluate(_ lhs: Decimal, _ op: Operator, _ rhs: Decimal, fractionDigits: Int) -> Decimal {
        switch op {
        case .add: return rounded(lhs + rhs, fractionDigits: fractionDigits)
        case .subtract: return rounded(lhs - rhs, fractionDigits: fractionDigits)
        case .multiply: return rounded(lhs * rhs, fractionDigits: fractionDigits)
        case .divide: return rhs == 0 ? lhs : rounded(lhs / rhs, fractionDigits: fractionDigits)
        }
    }

    /// Rounds to `fractionDigits` decimal places to keep multiply/divide from drifting.
    private static func rounded(_ value: Decimal, fractionDigits: Int) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, fractionDigits, .plain)
        return result
    }

    /// Canonical (period-separated, ungrouped) string for an exact `Decimal`.
    private static func canonicalString(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).description(withLocale: canonicalLocale)
    }

    /// Locale-formatted value with grouping and up to `fractionDigits` trimmed fraction digits.
    /// Uses the value-type `Decimal.FormatStyle` rather than a `NumberFormatter` so nothing is
    /// allocated per call (the render loop calls this on every keypad tap); the system caches the
    /// underlying ICU formatter internally.
    private static func grouped(_ value: Decimal, locale: Locale, fractionDigits: Int) -> String {
        value.formatted(
            .number.locale(locale).grouping(.automatic).precision(.fractionLength(0...fractionDigits))
        )
    }

    /// Formats the in-progress `entry` for display: groups the integer part and preserves the
    /// trailing separator and any fraction digits exactly as typed (so "1000," and "12.50" read
    /// back faithfully while editing).
    private func entryFormatted(locale: Locale) -> String {
        let separator = locale.decimalSeparator ?? "."
        let dotIndex = entry.firstIndex(of: ".")
        let integerDigits = dotIndex.map { String(entry[entry.startIndex..<$0]) } ?? entry
        let grouped = Self.groupedInteger(integerDigits, locale: locale)
        guard let dotIndex else { return grouped }
        let fraction = String(entry[entry.index(after: dotIndex)...])
        return grouped + separator + fraction
    }

    private static func groupedInteger(_ digits: String, locale: Locale) -> String {
        let source = digits.isEmpty ? "0" : digits
        guard let value = Decimal(string: source, locale: canonicalLocale) else { return source }
        return value.formatted(.number.locale(locale).grouping(.automatic).precision(.fractionLength(0)))
    }
}
