import Foundation

public enum TransactionAmountFormatter {

    public static func string(fromMinorUnits amount: Int64, currencyCode: String) -> String {
        let number = decimalNumber(fromMinorUnits: amount, currencyCode: currencyCode)
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.locale = .current
        return formatter.string(from: number) ?? "\(currencyCode) \(number.stringValue)"
    }

    public static func decimalString(fromMinorUnits amount: Int64, currencyCode: String = "", locale: Locale = .current) -> String {
        let number = decimalNumber(fromMinorUnits: amount, currencyCode: currencyCode)
        return decimalFormatter(currencyCode: currencyCode, locale: locale).string(from: number) ?? number.stringValue
    }

    public static func editableString(fromMinorUnits amount: Int64?, currencyCode: String = "", locale: Locale = .current) -> String {
        guard let amount else { return "" }
        let number = decimalNumber(fromMinorUnits: amount, currencyCode: currencyCode)
        let formatter = decimalFormatter(currencyCode: currencyCode, locale: locale)
        formatter.generatesDecimalNumbers = true
        return formatter.string(from: number) ?? number.stringValue
    }

    public static func parseMinorUnits(_ string: String, currencyCode: String = "", locale: Locale = .current) -> Int64? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.generatesDecimalNumbers = true
        formatter.locale = locale
        let normalized = trimmed.replacingOccurrences(of: formatter.currencySymbol ?? "", with: "")
        guard let number = formatter.number(from: normalized) as? NSDecimalNumber else { return nil }
        let s = CurrencyFractionDigits.scale(for: currencyCode)
        let scaled = number.multiplying(by: NSDecimalNumber(decimal: s))
        guard scaled != .notANumber,
              scaled.compare(NSDecimalNumber(value: Int64.max)) != .orderedDescending,
              scaled.compare(NSDecimalNumber(value: Int64.min)) != .orderedAscending
        else { return nil }
        return scaled.int64Value
    }

    private static func decimalNumber(fromMinorUnits amount: Int64, currencyCode: String) -> NSDecimalNumber {
        NSDecimalNumber(decimal: Decimal(amount) / CurrencyFractionDigits.scale(for: currencyCode))
    }

    private static func decimalFormatter(currencyCode: String, locale: Locale = .current) -> NumberFormatter {
        let fd = CurrencyFractionDigits.digits(for: currencyCode)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = fd
        formatter.maximumFractionDigits = fd
        formatter.locale = locale
        return formatter
    }
}
