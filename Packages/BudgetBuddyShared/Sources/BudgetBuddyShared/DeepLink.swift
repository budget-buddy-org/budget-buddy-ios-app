import Foundation

public enum DeepLink: Equatable {
    case dashboard(range: TimeRange? = nil)
    case transactions
    case filteredTransactions(TransactionsLaunchOptions)
    case addTransaction
    case prefilledAddTransaction(AddTransactionPrefill)

    private static let scheme = "budgetbuddy"
    // nonisolated(unsafe): configured once at init, never mutated — concurrent reads are safe.
    private nonisolated(unsafe) static let iso8601Formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    public var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        switch self {
        case .dashboard(let range):
            components.host = "dashboard"
            if let range {
                components.queryItems = [URLQueryItem(name: "range", value: range.rawValue)]
            }
        case .transactions:
            components.host = "transactions"
        case .filteredTransactions(let options):
            components.host = "transactions"
            components.queryItems = Self.queryItems(for: options)
        case .addTransaction:
            components.host = "add-transaction"
        case .prefilledAddTransaction(let prefill):
            components.host = "add-transaction"
            components.queryItems = Self.queryItems(for: prefill)
        }
        return components.url!
    }

    public init?(url: URL) {
        guard url.scheme == Self.scheme else { return nil }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        switch url.host {
        case "dashboard":
            let range = components?.queryItems?
                .first(where: { $0.name == "range" })
                .flatMap { TimeRange(rawValue: $0.value ?? "") }
            self = .dashboard(range: range)
        case "transactions":
            let options = Self.transactionsLaunchOptions(from: components?.queryItems ?? [])
            self = options.isEmpty ? .transactions : .filteredTransactions(options)
        case "add-transaction":
            let prefill = Self.addTransactionPrefill(from: components?.queryItems ?? [])
            self = prefill.isEmpty ? .addTransaction : .prefilledAddTransaction(prefill)
        default:                return nil
        }
    }
}

private extension DeepLink {
    static func queryItems(for options: TransactionsLaunchOptions) -> [URLQueryItem] {
        var items: [URLQueryItem] = []
        if let categoryId = options.categoryId {
            items.append(URLQueryItem(name: "categoryId", value: categoryId.uuidString))
        }
        if let timeRange = options.timeRange {
            items.append(URLQueryItem(name: "range", value: timeRange.rawValue))
        }
        if let type = options.type {
            items.append(URLQueryItem(name: "type", value: type.rawValue))
        }
        return items
    }

    static func queryItems(for prefill: AddTransactionPrefill) -> [URLQueryItem] {
        var items: [URLQueryItem] = []
        if let categoryId = prefill.categoryId {
            items.append(URLQueryItem(name: "categoryId", value: categoryId.uuidString))
        }
        if let amountMinorUnits = prefill.amountMinorUnits {
            items.append(URLQueryItem(name: "amount", value: String(amountMinorUnits)))
        }
        if let type = prefill.type {
            items.append(URLQueryItem(name: "type", value: type.rawValue))
        }
        if let currency = prefill.currency, !currency.isEmpty {
            items.append(URLQueryItem(name: "currency", value: currency))
        }
        if let date = prefill.date {
            items.append(URLQueryItem(name: "date", value: iso8601Formatter.string(from: date)))
        }
        if let note = prefill.note, !note.isEmpty {
            items.append(URLQueryItem(name: "note", value: note))
        }
        return items
    }

    static func transactionsLaunchOptions(from items: [URLQueryItem]) -> TransactionsLaunchOptions {
        TransactionsLaunchOptions(
            categoryId: items.firstValue(for: "categoryId").flatMap(UUID.init(uuidString:)),
            timeRange: items.firstValue(for: "range").flatMap(TimeRange.init(rawValue:)),
            type: items.firstValue(for: "type").flatMap(TransactionKind.init(rawValue:))
        )
    }

    static func addTransactionPrefill(from items: [URLQueryItem]) -> AddTransactionPrefill {
        AddTransactionPrefill(
            categoryId: items.firstValue(for: "categoryId").flatMap(UUID.init(uuidString:)),
            amountMinorUnits: items.firstValue(for: "amount").flatMap(Int64.init),
            type: items.firstValue(for: "type").flatMap(TransactionKind.init(rawValue:)),
            currency: items.firstValue(for: "currency"),
            date: items.firstValue(for: "date").flatMap { iso8601Formatter.date(from: $0) },
            note: items.firstValue(for: "note")
        )
    }
}

private extension Array where Element == URLQueryItem {
    func firstValue(for name: String) -> String? {
        first(where: { $0.name == name })?.value
    }
}
