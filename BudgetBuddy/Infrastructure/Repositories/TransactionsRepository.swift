import BudgetBuddyContracts
import Foundation
import OSLog

nonisolated struct TransactionListQuery: Sendable, Equatable {
    var page: Int = 0
    var size: Int = 20
    var query: String?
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
        Logger.core.debug("transactions.list: page=\(query.page)")
        do {
            return try await listTransactions(query: query)
        } catch {
            Logger.core.error("transactions.list: error — \(error)")
            throw errorMapper.map(error)
        }
    }

    func get(transactionID: UUID) async throws -> Transaction {
        Logger.core.debug("transactions.get: id=\(transactionID)")
        do {
            return try await TransactionsAPI.getTransaction(
                transactionId: transactionID,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            Logger.core.error("transactions.get: error — \(error)")
            throw errorMapper.map(error)
        }
    }

    func create(draft: TransactionDraft) async throws -> Transaction {
        Logger.core.debug("transactions.create")
        let transactionWrite = try makeWrite(from: draft)

        do {
            return try await TransactionsAPI.createTransaction(
                transactionWrite: transactionWrite,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            Logger.core.error("transactions.create: error — \(error)")
            throw errorMapper.map(error)
        }
    }

    func update(transactionID: UUID, draft: TransactionDraft) async throws -> Transaction {
        Logger.core.debug("transactions.update: id=\(transactionID)")
        let transactionUpdate = try makeUpdate(from: draft)

        do {
            return try await TransactionsAPI.updateTransaction(
                transactionId: transactionID,
                transactionUpdate: transactionUpdate,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            Logger.core.error("transactions.update: error — \(error)")
            throw errorMapper.map(error)
        }
    }

    func delete(transactionID: UUID) async throws {
        Logger.core.debug("transactions.delete: id=\(transactionID)")
        do {
            try await TransactionsAPI.deleteTransaction(
                transactionId: transactionID,
                apiConfiguration: client.apiConfiguration()
            )
        } catch {
            Logger.core.error("transactions.delete: error — \(error)")
            throw errorMapper.map(error)
        }
    }

    func invalidatedQuery(from query: TransactionListQuery) -> TransactionListQuery {
        var invalidated = query
        invalidated.page = 0
        return invalidated
    }

    private func listTransactions(query: TransactionListQuery) async throws(ErrorResponse) -> PaginatedTransactions {
        let configuration = client.apiConfiguration()
        let path = "/v1/transactions"
        let urlString = buildTransactionsListURL(path: path, query: query, basePath: configuration.basePath)

        let requestBuilderType: RequestBuilder<PaginatedTransactions>.Type = configuration.requestBuilderFactory.getBuilder()
        let requestBuilder = requestBuilderType.init(
            method: "GET",
            URLString: urlString,
            parameters: nil,
            headers: [:],
            requiresAuthentication: true,
            apiConfiguration: configuration
        )

        return try await requestBuilder.execute().body
    }

    private func buildTransactionsListURL(path: String, query: TransactionListQuery, basePath: String) -> String {
        let rawURL = basePath + path
        guard var components = URLComponents(string: rawURL) else {
            return rawURL
        }

        components.queryItems = APIHelper.mapValuesToQueryItems([
            "page": query.page,
            "size": query.size,
            "query": query.query.flatMap { $0.isEmpty ? nil : $0 },
            "categoryId": query.categoryId,
            "start": query.start.map(formatLocalDate),
            "end": query.end.map(formatLocalDate),
            "type": query.type?.rawValue,
            "sort": query.sort.rawValue,
        ])

        return components.string ?? rawURL
    }

    private func formatLocalDate(_ date: Date) -> String {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 0
        let month = components.month ?? 1
        let day = components.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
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
