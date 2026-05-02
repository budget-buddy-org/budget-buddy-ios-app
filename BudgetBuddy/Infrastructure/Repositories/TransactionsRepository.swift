import BudgetBuddyContracts
import Foundation

nonisolated struct TransactionListQuery: Sendable, Equatable {
    var page: Int = 0
    var size: Int = 20
    var categoryId: UUID?
    var start: Date?
    var end: Date?
    var type: TransactionType?
    var sort: TransactionsAPI.Sort_listTransactions = .desc
}

nonisolated struct TransactionDraft: Sendable, Equatable {
    var categoryId: UUID?
    var amountMinorUnits: Int64?
    var type: TransactionType = .expense
    var currency: String = "USD"
    var date: Date = .now
    var description: String = ""

    init(
        categoryId: UUID? = nil,
        amountMinorUnits: Int64? = nil,
        type: TransactionType = .expense,
        currency: String = "USD",
        date: Date = .now,
        description: String = ""
    ) {
        self.categoryId = categoryId
        self.amountMinorUnits = amountMinorUnits
        self.type = type
        self.currency = currency
        self.date = date
        self.description = description
    }

    init(transaction: Transaction) {
        self.categoryId = transaction.categoryId
        self.amountMinorUnits = transaction.amount
        self.type = transaction.type
        self.currency = transaction.currency
        self.date = transaction.date
        self.description = transaction.description ?? ""
    }
}

nonisolated protocol TransactionsRepository: Sendable {
    func list(query: TransactionListQuery) async throws -> PaginatedTransactions
    func get(transactionID: UUID) async throws -> Transaction
    func create(draft: TransactionDraft) async throws -> Transaction
    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction
    func delete(transactionID: UUID) async throws
    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery
}

nonisolated struct LiveTransactionsRepository: TransactionsRepository {
    private let client: AuthenticatedContractsClient
    private let errorMapper: ErrorMapper

    init(client: AuthenticatedContractsClient, errorMapper: ErrorMapper = ErrorMapper()) {
        self.client = client
        self.errorMapper = errorMapper
    }

    func list(query: TransactionListQuery) async throws -> PaginatedTransactions {
        do {
            return try await TransactionsAPI.listTransactions(
                page: query.page,
                size: query.size,
                categoryId: query.categoryId,
                start: query.start,
                end: query.end,
                type: query.type,
                sort: query.sort,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            throw errorMapper.map(error)
        }
    }

    func get(transactionID: UUID) async throws -> Transaction {
        do {
            return try await TransactionsAPI.getTransaction(
                transactionId: transactionID,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            throw errorMapper.map(error)
        }
    }

    func create(draft: TransactionDraft) async throws -> Transaction {
        let transactionWrite = try makeWrite(from: draft)

        do {
            return try await TransactionsAPI.createTransaction(
                transactionWrite: transactionWrite,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            throw errorMapper.map(error)
        }
    }

    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction {
        let transactionUpdate = try makeUpdate(from: draft)

        do {
            return try await TransactionsAPI.updateTransaction(
                transactionId: transactionID,
                transactionUpdate: transactionUpdate,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            throw errorMapper.map(error)
        }
    }

    func delete(transactionID: UUID) async throws {
        do {
            try await TransactionsAPI.deleteTransaction(
                transactionId: transactionID,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            throw errorMapper.map(error)
        }
    }

    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery {
        var invalidated = query
        invalidated.page = 0
        return invalidated
    }

    private func makeWrite(from draft: TransactionDraft) throws -> TransactionWrite {
        guard let categoryId = draft.categoryId else {
            throw AppError.configuration("Select a category.")
        }
        guard let amountMinorUnits = draft.amountMinorUnits, amountMinorUnits >= 1 else {
            throw AppError.configuration("Enter a valid amount.")
        }

        let trimmedCurrency = draft.currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard trimmedCurrency.count == 3 else {
            throw AppError.configuration("Currency must use a 3-letter code.")
        }

        let description = normalizedDescription(draft.description)
        return TransactionWrite(
            categoryId: categoryId,
            amount: amountMinorUnits,
            type: draft.type,
            currency: trimmedCurrency,
            date: draft.date,
            description: description
        )
    }

    private func makeUpdate(from draft: TransactionDraft) throws -> TransactionUpdate {
        let write = try makeWrite(from: draft)
        return TransactionUpdate(
            categoryId: write.categoryId,
            amount: write.amount,
            type: write.type,
            currency: write.currency,
            date: write.date,
            description: write.description
        )
    }

    private func normalizedDescription(_ description: String) -> String? {
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
