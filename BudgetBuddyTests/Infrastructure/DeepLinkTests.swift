import BudgetBuddyShared
import Foundation
import Testing

@Suite("DeepLink")
struct DeepLinkTests {
    @Test("dashboard range round-trips through query encoding")
    func dashboardRoundTrip() {
        let original = DeepLink.dashboard(range: .lastMonth)
        let decoded = DeepLink(url: original.url)
        #expect(decoded == original)
    }

    @Test("transactions filters round-trip through query encoding")
    func filteredTransactionsRoundTrip() {
        let options = TransactionsLaunchOptions(
            categoryId: UUID(uuidString: "11111111-1111-1111-1111-111111111111"),
            timeRange: .sixMonths,
            type: .expense
        )
        let original = DeepLink.filteredTransactions(options)
        let decoded = DeepLink(url: original.url)
        #expect(decoded == original)
    }

    @Test("add-transaction prefill round-trips through query encoding")
    func prefilledAddTransactionRoundTrip() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let prefill = AddTransactionPrefill(
            categoryId: UUID(uuidString: "22222222-2222-2222-2222-222222222222"),
            amountMinorUnits: 1234,
            type: .income,
            currency: "eur",
            date: date,
            note: "Salary"
        )
        let original = DeepLink.prefilledAddTransaction(prefill)
        let decoded = DeepLink(url: original.url)
        #expect(decoded == original)
    }
}
