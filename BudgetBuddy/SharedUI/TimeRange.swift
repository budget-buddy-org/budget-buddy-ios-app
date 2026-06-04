import Foundation

/// A selectable time period, shared by the Dashboard and Charts date selectors
/// so both screens offer the same options.
enum TimeRange: String, CaseIterable, Identifiable {
    case thisMonth
    case lastMonth
    case threeMonths
    case sixMonths
    case year
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .thisMonth: "This Month"
        case .lastMonth: "Last Month"
        case .threeMonths: "3M"
        case .sixMonths: "6M"
        case .year: "Year"
        case .all: "All"
        }
    }

    /// Date interval for the range, or `nil` for "all time".
    func interval(now: Date = .now, calendar: Calendar = .current) -> DateInterval? {
        switch self {
        case .all:
            return nil
        case .thisMonth:
            return calendar.dateInterval(of: .month, for: now)
        case .lastMonth:
            guard let lastMonth = calendar.date(byAdding: .month, value: -1, to: now) else { return nil }
            return calendar.dateInterval(of: .month, for: lastMonth)
        case .threeMonths:
            return Self.trailingInterval(months: 3, now: now, calendar: calendar)
        case .sixMonths:
            return Self.trailingInterval(months: 6, now: now, calendar: calendar)
        case .year:
            return Self.trailingInterval(months: 12, now: now, calendar: calendar)
        }
    }

    private static func trailingInterval(months: Int, now: Date, calendar: Calendar) -> DateInterval? {
        guard let end = calendar.dateInterval(of: .month, for: now)?.end,
              let startMonth = calendar.date(byAdding: .month, value: -(months - 1), to: now),
              let start = calendar.dateInterval(of: .month, for: startMonth)?.start else {
            return nil
        }
        return DateInterval(start: start, end: end)
    }
}
