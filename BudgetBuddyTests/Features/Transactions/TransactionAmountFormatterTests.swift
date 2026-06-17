import BudgetBuddyShared
import Foundation
import Testing
@testable import BudgetBuddy

@Suite("TransactionAmountFormatter")
struct TransactionAmountFormatterTests {

    /// Fixed period-separator locale so assertions are deterministic regardless of the
    /// simulator's region. The formatter defaults to `.current` in production for localized
    /// display; tests pin a locale to decouple serialization expectations from the host region.
    private static let posix = Locale(identifier: "en_US_POSIX")

    // MARK: - parseMinorUnits: blank input

    @Test("returns nil for empty and whitespace-only input", arguments: ["", "   ", "\t", "\n"])
    func parseMinorUnitsRejectsBlankInput(input: String) {
        #expect(TransactionAmountFormatter.parseMinorUnits(input, locale: Self.posix) == nil)
    }

    // MARK: - parseMinorUnits: valid numeric input (default 2-decimal scale)

    @Test("converts whole numbers to minor units (×100)")
    func parseWholeNumbers() {
        #expect(TransactionAmountFormatter.parseMinorUnits("1", locale: Self.posix) == 100)
        #expect(TransactionAmountFormatter.parseMinorUnits("10", locale: Self.posix) == 1000)
        #expect(TransactionAmountFormatter.parseMinorUnits("100", locale: Self.posix) == 10000)
    }

    @Test("converts decimal strings to minor units")
    func parseDecimalStrings() {
        #expect(TransactionAmountFormatter.parseMinorUnits("1.00", locale: Self.posix) == 100)
        #expect(TransactionAmountFormatter.parseMinorUnits("12.99", locale: Self.posix) == 1299)
        #expect(TransactionAmountFormatter.parseMinorUnits("0.01", locale: Self.posix) == 1)
        #expect(TransactionAmountFormatter.parseMinorUnits("999.99", locale: Self.posix) == 99999)
    }

    @Test("converts zero to zero minor units")
    func parseZero() {
        #expect(TransactionAmountFormatter.parseMinorUnits("0", locale: Self.posix) == 0)
        #expect(TransactionAmountFormatter.parseMinorUnits("0.00", locale: Self.posix) == 0)
    }

    // MARK: - parseMinorUnits: invalid input

    @Test("returns nil for non-numeric input", arguments: ["abc", "12abc", "!@#", "--"])
    func parseNonNumericReturnsNil(input: String) {
        #expect(TransactionAmountFormatter.parseMinorUnits(input, locale: Self.posix) == nil)
    }

    // MARK: - parseMinorUnits: Int64 overflow

    @Test(
        "returns nil for values whose minor units exceed Int64 (no silent overflow)",
        arguments: [
            "100000000000000000",        // 1e17 major → 1e19 minor, > Int64.max
            "92233720368547759",         // ×100 = 9223372036854775900, just over Int64.max
            "999999999999999999999999",  // absurdly large
        ]
    )
    func parseOverflowReturnsNil(input: String) {
        #expect(TransactionAmountFormatter.parseMinorUnits(input, locale: Self.posix) == nil)
    }

    @Test("parses the largest value that still fits in Int64 minor units")
    func parseInt64Boundary() {
        // 92233720368547758 × 100 = 9223372036854775800 ≤ Int64.max (9223372036854775807)
        #expect(
            TransactionAmountFormatter.parseMinorUnits("92233720368547758", locale: Self.posix) == 9_223_372_036_854_775_800
        )
    }

    // MARK: - decimalString

    @Test(
        "formats minor units as a plain decimal with two fraction digits",
        arguments: [
            (Int64(0), "0.00"),
            (100, "1.00"),
            (1299, "12.99"),
            (50000, "500.00"),
        ]
    )
    func decimalStringFormatting(minorUnits: Int64, expected: String) {
        #expect(TransactionAmountFormatter.decimalString(fromMinorUnits: minorUnits, locale: Self.posix) == expected)
    }

    // MARK: - editableString

    @Test("returns empty string for nil amount")
    func editableStringNil() {
        #expect(TransactionAmountFormatter.editableString(fromMinorUnits: nil, locale: Self.posix) == "")
    }

    @Test("returns a non-empty string for a valid amount")
    func editableStringNonEmpty() {
        let result = TransactionAmountFormatter.editableString(fromMinorUnits: 1299, locale: Self.posix)
        #expect(!result.isEmpty)
    }

    // MARK: - Round-trip (2-decimal default)

    @Test(
        "editableString output parses back to the original minor units",
        arguments: [Int64(1), 100, 1299, 50000, 1_000_000]
    )
    func roundTrip(minorUnits: Int64) {
        let formatted = TransactionAmountFormatter.editableString(fromMinorUnits: minorUnits, locale: Self.posix)
        let parsed = TransactionAmountFormatter.parseMinorUnits(formatted, locale: Self.posix)
        #expect(parsed == minorUnits)
    }

    // MARK: - Per-currency scaling

    @Test("JPY (0-decimal): 500 JPY minor units == 500")
    func parseJPY() {
        #expect(TransactionAmountFormatter.parseMinorUnits("500", currencyCode: "JPY", locale: Self.posix) == 500)
    }

    @Test("USD (2-decimal): 5.25 USD → 525 minor units")
    func parseUSD() {
        #expect(TransactionAmountFormatter.parseMinorUnits("5.25", currencyCode: "USD", locale: Self.posix) == 525)
    }

    @Test("KWD (3-decimal): 5.250 KWD → 5250 minor units")
    func parseKWD() {
        #expect(TransactionAmountFormatter.parseMinorUnits("5.250", currencyCode: "KWD", locale: Self.posix) == 5250)
    }

    @Test("JPY string(fromMinorUnits:currencyCode:) formats 500 without decimal places")
    func stringJPY() {
        let result = TransactionAmountFormatter.string(fromMinorUnits: 500, currencyCode: "JPY")
        #expect(result.contains("500"))
        #expect(!result.contains("."))
    }

    @Test("USD (2-decimal): 525 minor units converts to 5.25 major units")
    func decimalStringUSD() {
        let result = TransactionAmountFormatter.decimalString(
            fromMinorUnits: 525, currencyCode: "USD", locale: Self.posix
        )
        #expect(result == "5.25")
    }

    @Test("per-currency round-trip: editableString → parseMinorUnits", arguments: [
        ("JPY", Int64(500)),
        ("USD", Int64(525)),
        ("KWD", Int64(5250)),
    ])
    func roundTripPerCurrency(currencyCode: String, minorUnits: Int64) {
        let formatted = TransactionAmountFormatter.editableString(
            fromMinorUnits: minorUnits, currencyCode: currencyCode, locale: Self.posix
        )
        let parsed = TransactionAmountFormatter.parseMinorUnits(
            formatted, currencyCode: currencyCode, locale: Self.posix
        )
        #expect(parsed == minorUnits)
    }
}
