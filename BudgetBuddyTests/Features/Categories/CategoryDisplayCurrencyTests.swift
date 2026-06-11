import BudgetBuddyContracts
import BudgetBuddySharedUI
import Foundation
import Testing
@testable import BudgetBuddy

@Suite("Category display currency")
struct CategoryDisplayCurrencyTests {

    // MARK: - CurrencyResolver

    @Test("dominant returns the most frequent currency")
    func dominantPicksMostFrequent() {
        let txns = [
            transaction(currency: "EUR"),
            transaction(currency: "USD"),
            transaction(currency: "EUR"),
        ]
        #expect(CurrencyResolver.dominant(in: txns) == "EUR")
    }

    @Test("dominant returns nil for no transactions")
    func dominantEmpty() {
        #expect(CurrencyResolver.dominant(in: []) == nil)
    }

    @Test("primary falls back to the locale currency when there are no transactions")
    func primaryFallsBack() {
        #expect(CurrencyResolver.primary(from: []) == CurrencyResolver.fallback)
    }

    // MARK: - CategoriesFeatureModel

    @MainActor
    @Test("display currency follows the user's transactions, not the device locale")
    func displayCurrencyDerivesFromTransactions() async {
        let model = CategoriesFeatureModel(
            store: CategoryStore(repository: FixedCategoriesRepository(categories: [
                Category(id: UUID(), name: "Groceries", monthlyBudget: 50_000)
            ])),
            transactionsRepository: FixedTransactionsRepository(transactions: [
                transaction(currency: "GBP"),
                transaction(currency: "GBP"),
                transaction(currency: "USD"),
            ])
        )

        await model.reload()

        #expect(model.displayCurrency == "GBP")
    }

    @MainActor
    @Test("display currency keeps the fallback when the user has no transactions")
    func displayCurrencyFallsBackWithoutTransactions() async {
        let model = CategoriesFeatureModel(
            store: CategoryStore(repository: FixedCategoriesRepository(categories: [
                Category(id: UUID(), name: "Groceries", monthlyBudget: 50_000)
            ])),
            transactionsRepository: FixedTransactionsRepository(transactions: [])
        )

        await model.reload()

        #expect(model.displayCurrency == CurrencyResolver.fallback)
    }

    private func transaction(currency: String) -> Transaction {
        Transaction(
            id: UUID(),
            categoryId: UUID(),
            amount: 1000,
            type: .expense,
            currency: currency,
            date: .now
        )
    }
}
