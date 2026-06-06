import Foundation

public enum TransactionAmountFormatter {
    private static let scale: Decimal = 100

    public static func string(fromMinorUnits amount: Int64, currencyCode: String) -> String {
        let number = decimalNumber(fromMinorUnits: amount)
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.locale = .current
        return formatter.string(from: number) ?? "\(currencyCode) \(number.stringValue)"
    }

    public static func decimalString(fromMinorUnits amount: Int64, locale: Locale = .current) -> String {
        let number = decimalNumber(fromMinorUnits: amount)
        return decimalFormatter(locale: locale).string(from: number) ?? number.stringValue
    }

    public static func editableString(fromMinorUnits amount: Int64?, locale: Locale = .current) -> String {
        guard let amount else { return "" }
        let number = decimalNumber(fromMinorUnits: amount)
        let formatter = decimalFormatter(locale: locale)
        formatter.generatesDecimalNumbers = true
        return formatter.string(from: number) ?? number.stringValue
    }

    public static func parseMinorUnits(_ string: String, locale: Locale = .current) -> Int64? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.generatesDecimalNumbers = true
        formatter.locale = locale
        let normalized = trimmed.replacingOccurrences(of: formatter.currencySymbol ?? "", with: "")
        guard let number = formatter.number(from: normalized) as? NSDecimalNumber else { return nil }
        let scaled = number.multiplying(by: NSDecimalNumber(decimal: scale))
        guard scaled != .notANumber,
              scaled.compare(NSDecimalNumber(value: Int64.max)) != .orderedDescending,
              scaled.compare(NSDecimalNumber(value: Int64.min)) != .orderedAscending
        else { return nil }
        return scaled.int64Value
    }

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
