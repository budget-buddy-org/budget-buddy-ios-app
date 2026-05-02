import Foundation

enum TransactionAmountFormatter {
    private static let scale: Decimal = 100

    static func string(fromMinorUnits amount: Int64, currencyCode: String) -> String {
        let number = NSDecimalNumber(decimal: Decimal(amount) / scale)
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.locale = .current
        return formatter.string(from: number) ?? "\(currencyCode) \(number.stringValue)"
    }

    static func editableString(fromMinorUnits amount: Int64?, currencyCode: String) -> String {
        guard let amount else { return "" }
        let number = NSDecimalNumber(decimal: Decimal(amount) / scale)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.generatesDecimalNumbers = true
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.locale = .current
        return formatter.string(from: number) ?? number.stringValue
    }

    static func parseMinorUnits(_ string: String) -> Int64? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.generatesDecimalNumbers = true
        formatter.locale = .current

        let normalized = trimmed.replacingOccurrences(of: formatter.currencySymbol ?? "", with: "")
        guard let number = formatter.number(from: normalized) as? NSDecimalNumber else {
            return nil
        }

        let scaled = number.multiplying(by: NSDecimalNumber(decimal: scale))
        return scaled.int64Value
    }
}
