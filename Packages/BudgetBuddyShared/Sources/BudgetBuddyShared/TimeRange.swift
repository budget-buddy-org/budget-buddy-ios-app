import AppIntents
import Foundation

/// A selectable time period, shared by the Dashboard, Charts, and widget configuration.
public enum TimeRange: String, CaseIterable, Identifiable, Sendable, Codable {
    case thisMonth
    case lastMonth
    case threeMonths
    case sixMonths
    case year
    case all

    public var id: String { rawValue }

    public var title: String {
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
    public func interval(now: Date = .now, calendar: Calendar = .current) -> DateInterval? {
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

extension TimeRange: AppEnum {
    public static var typeDisplayRepresentation: TypeDisplayRepresentation { "Time Range" }
    public static var caseDisplayRepresentations: [TimeRange: DisplayRepresentation] {
        [
            .thisMonth:   "This Month",
            .lastMonth:   "Last Month",
            .threeMonths: "Last 3 Months",
            .sixMonths:   "Last 6 Months",
            .year:        "This Year",
            .all:         "All Time",
        ]
    }
}
