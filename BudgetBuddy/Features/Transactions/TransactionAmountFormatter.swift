import Foundation

enum TransactionAmountFormatter {
    private static let scale: Decimal = 100

    static func string(fromMinorUnits amount: Int64, currencyCode: String) -> String {
        let number = decimalNumber(fromMinorUnits: amount)
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.locale = .current
        return formatter.string(from: number) ?? "\(currencyCode) \(number.stringValue)"
    }

    /// Formats minor units as a plain decimal (two fraction digits, no currency symbol).
    /// Use for values that carry no currency context, e.g. category monthly budgets.
    ///
    /// `locale` defaults to `.current` so user-facing output stays localized; tests inject
    /// a fixed locale to assert deterministic output regardless of the simulator region.
    static func decimalString(fromMinorUnits amount: Int64, locale: Locale = .current) -> String {
        let number = decimalNumber(fromMinorUnits: amount)
        return decimalFormatter(locale: locale).string(from: number) ?? number.stringValue
    }

    static func editableString(fromMinorUnits amount: Int64?, locale: Locale = .current) -> String {
        guard let amount else { return "" }
        let number = decimalNumber(fromMinorUnits: amount)
        let formatter = decimalFormatter(locale: locale)
        formatter.generatesDecimalNumbers = true
        return formatter.string(from: number) ?? number.stringValue
    }

    static func parseMinorUnits(_ string: String, locale: Locale = .current) -> Int64? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.generatesDecimalNumbers = true
        formatter.locale = locale

        let normalized = trimmed.replacingOccurrences(of: formatter.currencySymbol ?? "", with: "")
        guard let number = formatter.number(from: normalized) as? NSDecimalNumber else {
            return nil
        }

        let scaled = number.multiplying(by: NSDecimalNumber(decimal: scale))
        // Reject values that don't fit in Int64 (the backend's `int64` amount type).
        // `NSDecimalNumber.int64Value` is undefined past the Int64 range — returning a
        // garbage/clamped number here would silently corrupt the amount.
        guard scaled != .notANumber,
              scaled.compare(NSDecimalNumber(value: Int64.max)) != .orderedDescending,
              scaled.compare(NSDecimalNumber(value: Int64.min)) != .orderedAscending
        else {
            return nil
        }
        return scaled.int64Value
    }

    /// Converts integer minor units (e.g. cents) to a decimal major-unit value.
    /// Single source of truth for the minor-units invariant used across the app.
    private static func decimalNumber(fromMinorUnits amount: Int64) -> NSDecimalNumber {
        NSDecimalNumber(decimal: Decimal(amount) / scale)
    }

    private static func decimalFormatter(locale: Locale = .current) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.locale = locale
        return formatter
    }
}
