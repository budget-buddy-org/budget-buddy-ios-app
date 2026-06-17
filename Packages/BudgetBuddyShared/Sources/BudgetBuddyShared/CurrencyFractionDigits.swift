import Foundation

/// ISO 4217 minor-unit metadata for a currency code.
///
/// Used to convert between the API's minor-unit integers and major-unit display values.
/// Delegates to the system ICU data via `NumberFormatter` so the lookup stays accurate
/// without a hard-coded table.
public enum CurrencyFractionDigits {

    /// Number of minor-unit decimal places for `currencyCode`.
    ///
    /// Examples: USD/EUR → 2, JPY/KRW → 0, KWD/BHD → 3.
    /// Unknown or empty codes fall back to 2.
    public static func digits(for currencyCode: String) -> Int {
        guard !currencyCode.isEmpty else { return 2 }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        return formatter.maximumFractionDigits
    }

    /// The minor-unit scale factor: 10^`digits(for:currencyCode)`.
    ///
    /// USD/EUR → 100, JPY → 1, KWD → 1000.
    public static func scale(for currencyCode: String) -> Decimal {
        let d = digits(for: currencyCode)
        var s: Decimal = 1
        for _ in 0..<d { s *= 10 }
        return s
    }
}
