import BudgetBuddyContracts
import Foundation
import Testing
@testable import BudgetBuddy

// Tests for the validation logic inside LiveTransactionsRepository.makeWrite().
// makeWrite() is private, but it runs before any network call, so calling
// create()/update() with an invalid draft still exercises it without hitting the network.

@Suite("LiveTransactionsRepository draft validation")
struct TransactionDraftValidationTests {

    private var repository: LiveTransactionsRepository {
        LiveTransactionsRepository(client: NeverCalledContractsClient())
    }

    // MARK: - Missing category

    @Test("create throws an AppError when the draft has no category")
    func missingCategoryThrowsOnCreate() async {
        var draft = TransactionDraft()
        draft.categoryId = nil
        draft.amountMinorUnits = 500

        await #expect(throws: AppError.self) {
            _ = try await repository.create(draft: draft)
        }
    }

    @Test("update throws an AppError when the draft has no category")
    func missingCategoryThrowsOnUpdate() async {
        var draft = TransactionDraft()
        draft.categoryId = nil
        draft.amountMinorUnits = 500

        await #expect(throws: AppError.self) {
            _ = try await repository.update(transactionID: UUID(), draft: draft)
        }
    }

    // MARK: - Invalid amount

    @Test("create throws when amountMinorUnits is nil")
    func nilAmountThrows() async {
        var draft = TransactionDraft()
        draft.categoryId = UUID()
        draft.amountMinorUnits = nil

        await #expect(throws: AppError.self) {
            _ = try await repository.create(draft: draft)
        }
    }

    @Test("create throws when amountMinorUnits is zero (less than the required minimum of 1)")
    func zeroAmountThrows() async {
        var draft = TransactionDraft()
        draft.categoryId = UUID()
        draft.amountMinorUnits = 0

        await #expect(throws: AppError.self) {
            _ = try await repository.create(draft: draft)
        }
    }

    @Test("create throws for negative minor unit amounts")
    func negativeAmountThrows() async {
        var draft = TransactionDraft()
        draft.categoryId = UUID()
        draft.amountMinorUnits = -1

        await #expect(throws: AppError.self) {
            _ = try await repository.create(draft: draft)
        }
    }

    // MARK: - Invalid currency

    @Test(
        "create throws for currency codes that are not exactly 3 characters",
        arguments: ["", "US", "USDT", "US D"]
    )
    func invalidCurrencyLengthThrows(currency: String) async {
        var draft = TransactionDraft()
        draft.categoryId = UUID()
        draft.amountMinorUnits = 500
        draft.currency = currency

        await #expect(throws: AppError.self) {
            _ = try await repository.create(draft: draft)
        }
    }

    // MARK: - invalidatedQuery

    @Test("invalidatedQuery resets page to zero while preserving all other filter fields")
    func invalidatedQueryResetsPage() {
        var query = TransactionListQuery()
        query.page = 5
        query.size = 50
        query.query = "rent"
        query.type = .expense
        query.sort = .asc

        let result = repository.invalidatedQuery(from: query)

        #expect(result.page == 0)
        #expect(result.size == query.size)
        #expect(result.query == query.query)
        #expect(result.type == query.type)
        #expect(result.sort == query.sort)
    }
}

// MARK: - Test double

// apiConfiguration() is never reached because makeWrite() throws before any network call.
private struct NeverCalledContractsClient: AuthenticatedContractsClient {
    func apiConfiguration() -> BudgetBuddyContractsAPIConfiguration {
        fatalError("apiConfiguration() must not be called in draft-validation tests")
    }
}
