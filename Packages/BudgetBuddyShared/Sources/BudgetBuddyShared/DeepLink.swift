import Foundation

public enum DeepLink: Equatable {
    case dashboard(range: TimeRange? = nil)
    case transactions
    case addTransaction

    private static let scheme = "budgetbuddy"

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
        case .addTransaction:
            components.host = "add-transaction"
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
        case "transactions":    self = .transactions
        case "add-transaction": self = .addTransaction
        default:                return nil
        }
    }
}
