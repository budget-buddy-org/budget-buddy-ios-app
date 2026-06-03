import Foundation
import Testing
@testable import BudgetBuddy

@Suite("ChartsFeatureModel.TimeRange.interval")
struct ChartsTimeRangeTests {

    // Fixed UTC calendar so tests are not affected by the runner's local timezone
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private func date(year: Int, month: Int, day: Int = 1) -> Date {
        var comps = DateComponents()
        comps.timeZone = TimeZone(identifier: "UTC")!
        comps.year = year
        comps.month = month
        comps.day = day
        return calendar.date(from: comps)!
    }

    // MARK: - .all

    @Test("'all' returns nil (no date boundaries)")
    func allRangeReturnsNil() {
        #expect(ChartsFeatureModel.TimeRange.all.interval(now: date(year: 2025, month: 6, day: 15), calendar: calendar) == nil)
    }

    // MARK: - .thisMonth

    @Test("'thisMonth' starts on the first of the current month")
    func thisMonthStart() throws {
        let interval = try #require(
            ChartsFeatureModel.TimeRange.thisMonth.interval(now: date(year: 2025, month: 6, day: 15), calendar: calendar)
        )
        let comps = calendar.dateComponents([.year, .month, .day], from: interval.start)
        #expect(comps.year == 2025)
        #expect(comps.month == 6)
        #expect(comps.day == 1)
    }

    @Test("'thisMonth' end falls within the current month")
    func thisMonthEnd() throws {
        let interval = try #require(
            ChartsFeatureModel.TimeRange.thisMonth.interval(now: date(year: 2025, month: 6, day: 15), calendar: calendar)
        )
        // Subtract one second so we stay inside the month boundary
        let lastMoment = interval.end.addingTimeInterval(-1)
        let comps = calendar.dateComponents([.year, .month], from: lastMoment)
        #expect(comps.year == 2025)
        #expect(comps.month == 6)
    }

    // MARK: - .lastMonth

    @Test("'lastMonth' covers the previous calendar month")
    func lastMonthBoundaries() throws {
        let interval = try #require(
            ChartsFeatureModel.TimeRange.lastMonth.interval(now: date(year: 2025, month: 6, day: 15), calendar: calendar)
        )
        let startComps = calendar.dateComponents([.year, .month, .day], from: interval.start)
        #expect(startComps.year == 2025)
        #expect(startComps.month == 5)
        #expect(startComps.day == 1)

        let lastMoment = interval.end.addingTimeInterval(-1)
        let endComps = calendar.dateComponents([.year, .month], from: lastMoment)
        #expect(endComps.year == 2025)
        #expect(endComps.month == 5)
    }

    @Test("'lastMonth' wraps correctly from January back to December of the prior year")
    func lastMonthYearBoundary() throws {
        let interval = try #require(
            ChartsFeatureModel.TimeRange.lastMonth.interval(now: date(year: 2025, month: 1, day: 10), calendar: calendar)
        )
        let comps = calendar.dateComponents([.year, .month], from: interval.start)
        #expect(comps.year == 2024)
        #expect(comps.month == 12)
    }

    // MARK: - .threeMonths

    @Test("'threeMonths' starts at the beginning of the month three months ago (trailing window)")
    func threeMonthsStart() throws {
        // June 2025: trailing 3 months = April, May, June → starts April 1
        let interval = try #require(
            ChartsFeatureModel.TimeRange.threeMonths.interval(now: date(year: 2025, month: 6, day: 15), calendar: calendar)
        )
        let comps = calendar.dateComponents([.year, .month, .day], from: interval.start)
        #expect(comps.year == 2025)
        #expect(comps.month == 4)
        #expect(comps.day == 1)
    }

    @Test("'threeMonths' end falls within the current month")
    func threeMonthsEnd() throws {
        let interval = try #require(
            ChartsFeatureModel.TimeRange.threeMonths.interval(now: date(year: 2025, month: 6, day: 15), calendar: calendar)
        )
        let comps = calendar.dateComponents([.year, .month], from: interval.end.addingTimeInterval(-1))
        #expect(comps.year == 2025)
        #expect(comps.month == 6)
    }

    // MARK: - .sixMonths

    @Test("'sixMonths' starts at the beginning of the month six months ago (trailing window)")
    func sixMonthsStart() throws {
        // June 2025: trailing 6 months = Jan–Jun → starts January 1
        let interval = try #require(
            ChartsFeatureModel.TimeRange.sixMonths.interval(now: date(year: 2025, month: 6, day: 15), calendar: calendar)
        )
        let comps = calendar.dateComponents([.year, .month, .day], from: interval.start)
        #expect(comps.year == 2025)
        #expect(comps.month == 1)
        #expect(comps.day == 1)
    }

    // MARK: - .year

    @Test("'year' starts twelve months before the current month")
    func yearStart() throws {
        // June 2025: trailing 12 months → starts July 2024
        let interval = try #require(
            ChartsFeatureModel.TimeRange.year.interval(now: date(year: 2025, month: 6, day: 15), calendar: calendar)
        )
        let comps = calendar.dateComponents([.year, .month, .day], from: interval.start)
        #expect(comps.year == 2024)
        #expect(comps.month == 7)
        #expect(comps.day == 1)
    }

    // MARK: - Shared invariants

    @Test(
        "all non-nil intervals have a positive duration",
        arguments: ChartsFeatureModel.TimeRange.allCases.filter { $0 != .all }
    )
    func positiveIntervalDuration(range: ChartsFeatureModel.TimeRange) throws {
        let interval = try #require(range.interval(now: date(year: 2025, month: 6, day: 15), calendar: calendar))
        #expect(interval.duration > 0)
    }
}
