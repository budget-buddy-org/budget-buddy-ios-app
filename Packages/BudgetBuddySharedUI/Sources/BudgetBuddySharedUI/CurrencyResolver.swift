import BudgetBuddyContracts
import Foundation

/// Resolves the currency the app should display amounts in.
///
/// Some values carry no currency of their own — most notably category monthly
/// budgets, which the data model stores as a bare integer. Those are shown in
/// the user's *primary* currency: the one most of their transactions use. This
/// is the same rule the Dashboard and Charts apply, so every screen agrees on a
/// single display currency instead of, say, falling back to the device locale.
public enum CurrencyResolver {

    /// Currency to use when no transaction currency can be inferred (e.g. a brand
    /// new account with no transactions). Matches the default a freshly created
    /// transaction would adopt — the user's locale currency.
    public static var fallback: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    /// The most frequently used currency among the given transactions, or `nil`
    /// when the collection is empty.
    public static func dominant(in transactions: [Transaction]) -> String? {
        var counts: [String: Int] = [:]
        for transaction in transactions {
            counts[transaction.currency, default: 0] += 1
        }
        return counts.max { $0.value < $1.value }?.key
    }

    /// The dominant transaction currency, falling back to ``fallback`` when there
    /// are no transactions to infer from.
    public static func primary(from transactions: [Transaction]) -> String {
        dominant(in: transactions) ?? fallback
    }
}
