import Testing
@testable import BudgetBuddy

@Suite("TransactionAmountFormatter")
struct TransactionAmountFormatterTests {

    // MARK: - parseMinorUnits: blank input

    @Test("returns nil for empty and whitespace-only input", arguments: ["", "   ", "\t", "\n"])
    func parseMinorUnitsRejectsBlankInput(input: String) {
        #expect(TransactionAmountFormatter.parseMinorUnits(input) == nil)
    }

    // MARK: - parseMinorUnits: valid numeric input

    @Test("converts whole numbers to minor units (×100)")
    func parseWholeNumbers() {
        #expect(TransactionAmountFormatter.parseMinorUnits("1") == 100)
        #expect(TransactionAmountFormatter.parseMinorUnits("10") == 1000)
        #expect(TransactionAmountFormatter.parseMinorUnits("100") == 10000)
    }

    @Test("converts decimal strings to minor units")
    func parseDecimalStrings() {
        #expect(TransactionAmountFormatter.parseMinorUnits("1.00") == 100)
        #expect(TransactionAmountFormatter.parseMinorUnits("12.99") == 1299)
        #expect(TransactionAmountFormatter.parseMinorUnits("0.01") == 1)
        #expect(TransactionAmountFormatter.parseMinorUnits("999.99") == 99999)
    }

    @Test("converts zero to zero minor units")
    func parseZero() {
        #expect(TransactionAmountFormatter.parseMinorUnits("0") == 0)
        #expect(TransactionAmountFormatter.parseMinorUnits("0.00") == 0)
    }

    // MARK: - parseMinorUnits: invalid input

    @Test("returns nil for non-numeric input", arguments: ["abc", "12abc", "!@#", "--"])
    func parseNonNumericReturnsNil(input: String) {
        #expect(TransactionAmountFormatter.parseMinorUnits(input) == nil)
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
        #expect(TransactionAmountFormatter.decimalString(fromMinorUnits: minorUnits) == expected)
    }

    // MARK: - editableString

    @Test("returns empty string for nil amount")
    func editableStringNil() {
        #expect(TransactionAmountFormatter.editableString(fromMinorUnits: nil) == "")
    }

    @Test("returns a non-empty string for a valid amount")
    func editableStringNonEmpty() {
        let result = TransactionAmountFormatter.editableString(fromMinorUnits: 1299)
        #expect(!result.isEmpty)
    }

    // MARK: - Round-trip

    @Test(
        "editableString output parses back to the original minor units",
        arguments: [Int64(1), 100, 1299, 50000, 1_000_000]
    )
    func roundTrip(minorUnits: Int64) {
        let formatted = TransactionAmountFormatter.editableString(fromMinorUnits: minorUnits)
        let parsed = TransactionAmountFormatter.parseMinorUnits(formatted)
        #expect(parsed == minorUnits)
    }
}
