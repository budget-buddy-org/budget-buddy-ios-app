import BudgetBuddyShared
import BudgetBuddySharedUI
import FactoryKit
import Foundation
import Observation
import OSLog
import WidgetKit

@MainActor
@Observable
final class DashboardFeatureModel {
    enum ViewState: Equatable {
        case idle
        case loading
        case loaded
        case empty
        case error(AppError)
    }

    private let repository: DashboardRepository

    private(set) var summary: DashboardSummary?
    private(set) var viewState: ViewState = .idle
    private(set) var isRefreshing = false
    /// A background refresh failed while an existing summary is still on screen. Surfaced as a
    /// non-blocking toast — see `errorToast` — instead of replacing the dashboard with an error.
    private(set) var transientErrorMessage: String?

    func dismissTransientError() {
        transientErrorMessage = nil
    }

    /// Per-range summaries kept for the lifetime of the model so returning to a
    /// previously viewed range paints instantly (stale-while-revalidate) instead
    /// of flashing a skeleton through another full network round-trip.
    private var cache: [String: DashboardSummary] = [:]

    /// Cache key for the current selection: a stable string that uniquely
    /// identifies the active period (preset rawValue or a month/year pair).
    private var cacheKey: String {
        guard let month = selectedMonth else { return selectedRange.rawValue }
        let comps = Calendar.current.dateComponents([.year, .month], from: month)
        return "month_\(comps.year ?? 0)_\(comps.month ?? 0)"
    }

    /// Stable identity for the active period. A change here drives the on-page
    /// navigator's slide transition between months.
    var periodKey: String { cacheKey }

    /// Effective date interval used for all fetches.
    private var effectiveInterval: DateInterval? {
        if let month = selectedMonth {
            Calendar.current.dateInterval(of: .month, for: month)
        } else {
            selectedRange.interval()
        }
    }

    /// Changing the range loads the new period. The setter drives loading (mirrors
    /// `ChartsFeatureModel`) so the view needs only a single first-load `.task`,
    /// which removes the launch double-load that the old separate range `.task` +
    /// restore `.task` produced.
    var selectedRange: TimeRange = .thisMonth {
        didSet {
            guard oldValue != selectedRange else { return }
            applyCurrentSelectionState()
            Task { await loadForCurrentRange() }
        }
    }

    /// When set, data is loaded for this specific calendar month instead of `selectedRange`.
    var selectedMonth: Date? {
        didSet {
            guard oldValue != selectedMonth else { return }
            applyCurrentSelectionState()
            Task { await loadForCurrentRange() }
        }
    }

    init(repository: DashboardRepository? = nil) {
        self.repository = repository ?? Container.shared.dashboardRepository()
    }

    func loadIfNeeded() async {
        guard viewState == .idle else {
            Logger.ui.debug("dashboard: loadIfNeeded skipped, state=\(String(describing: self.viewState))")
            return
        }
        await loadForCurrentRange()
    }

    /// Shows any cached summary for the current selection immediately, then revalidates
    /// quietly in the background; falls back to a skeleton-fronted load on first visit.
    private func loadForCurrentRange() async {
        if let cached = cache[cacheKey] {
            summary = cached
            viewState = cached.breakdowns.isEmpty ? .empty : .loaded
            await reload(silent: true)
        } else {
            await reload(silent: false)
        }
    }

    /// Fetches the summary for the current range.
    ///
    /// - Parameter silent: When `true`, existing on-screen data is kept while the
    ///   refresh runs (no skeleton) — used for cache hits and pull-to-refresh. When
    ///   `false`, the screen is cleared to a skeleton first so a fresh range never
    ///   shows another period's stale numbers.
    func reload(silent: Bool = false) async {
        // Pin the selection for this fetch. Changes spawn their own (uncancelled)
        // load tasks, so a slow in-flight request can resolve after the user has
        // moved on — the guards below drop those stale results instead of writing
        // one period's data under another.
        let range    = selectedRange
        let month    = selectedMonth
        let key      = cacheKey
        let interval = effectiveInterval          // pin before first await
        Logger.ui.debug("dashboard: reload key=\(key) silent=\(silent)")
        if !silent {
            summary = nil
            viewState = .loading
        }
        do {
            let result = try await repository.fetchSummary(in: interval)
            guard range == selectedRange, month == selectedMonth else { return }
            cache[key] = result
            summary = result
            viewState = result.breakdowns.isEmpty ? .empty : .loaded
            Logger.ui.debug("dashboard: loaded summary")
            Task.detached(priority: .utility) {
                let snapshot = WidgetSnapshot(result)
                try? WidgetSnapshotStore.save(snapshot)
                try? WidgetSnapshotStore.save(snapshot, for: range)
                WidgetCenter.shared.reloadAllTimelines()
            }
        } catch {
            Logger.ui.error("dashboard: reload error — \(error)")
            guard range == selectedRange, month == selectedMonth else { return }
            // Keep existing data on screen when a refresh fails: surface a transient toast if a
            // summary is already showing, and only fall through to a full-screen error when
            // there's nothing to show.
            if summary == nil {
                viewState = .error(.from(error))
            } else {
                transientErrorMessage = AppError.from(error).localizedDescription
            }
        }
    }

    func refresh() async {
        isRefreshing = true
        defer { isRefreshing = false }
        await reload(silent: true)
    }

    /// Synchronously reflects the cached state for the current selection. Called
    /// from the selection setters before the async load task so an animated period
    /// change (chevron tap or swipe) shows the correct data the instant the slide
    /// begins, rather than a frame later when the load task first runs — a cache
    /// hit paints the stored summary, a miss drops straight to the skeleton.
    private func applyCurrentSelectionState() {
        if let cached = cache[cacheKey] {
            summary = cached
            viewState = cached.breakdowns.isEmpty ? .empty : .loaded
        } else {
            summary = nil
            viewState = .loading
        }
    }

    // MARK: - Month navigation

    /// The single calendar month currently displayed, or `nil` when a multi-month
    /// preset range (3M/6M/Year/All) is active. The presets that resolve to exactly
    /// one month — This Month / Last Month — report that month so the navigator can
    /// step away from them.
    var displayedMonth: Date? {
        let calendar = Calendar.current
        if let selectedMonth {
            return calendar.dateInterval(of: .month, for: selectedMonth)?.start
        }
        switch selectedRange {
        case .thisMonth:
            return calendar.dateInterval(of: .month, for: .now)?.start
        case .lastMonth:
            guard let lastMonth = calendar.date(byAdding: .month, value: -1, to: .now) else { return nil }
            return calendar.dateInterval(of: .month, for: lastMonth)?.start
        default:
            return nil
        }
    }

    /// Whether the current selection is a single month (so it can be stepped or swiped).
    var isMonthSelection: Bool { displayedMonth != nil }

    /// Start of the current calendar month — the upper bound for month navigation.
    var currentMonthStart: Date {
        let calendar = Calendar.current
        return calendar.dateInterval(of: .month, for: .now)?.start ?? calendar.startOfDay(for: .now)
    }

    /// Whether the navigator is showing the current month (hides the "This Month" pill).
    var isViewingCurrentMonth: Bool {
        isMonthSelection && displayedMonth == currentMonthStart
    }

    // Cached so the ~36-element strip (with its per-month date formatting) is built
    // only when the visible window actually changes — not on every `body` pass that
    // happens to read `navigatorMonths` (e.g. each async summary update). Ignored by
    // Observation so writing the cache from the getter doesn't invalidate views.
    @ObservationIgnored private var navigatorMonthsCache: [NavigatorMonth] = []
    @ObservationIgnored private var navigatorMonthsCacheKey = ""

    /// Pre-formatted months for the navigator strip: a fixed window of recent months
    /// up to (and including) the current month, extended to cover the selected month
    /// if it falls outside — e.g. a far-past or future month chosen via the picker.
    /// No future months appear unless one is explicitly selected.
    var navigatorMonths: [NavigatorMonth] {
        let calendar = Calendar.current
        let current = currentMonthStart
        var lower = calendar.date(byAdding: .month, value: -35, to: current) ?? current
        var upper = current
        if let selected = displayedMonth {
            if selected < lower { lower = selected }
            if selected > upper { upper = selected }
        }

        let key = "\(Int(lower.timeIntervalSinceReferenceDate))-\(Int(upper.timeIntervalSinceReferenceDate))"
        if key == navigatorMonthsCacheKey { return navigatorMonthsCache }

        var months: [NavigatorMonth] = []
        var cursor = lower
        while cursor <= upper {
            months.append(NavigatorMonth(
                id: cursor,
                shortLabel: cursor.formatted(.dateTime.month(.abbreviated)),
                fullLabel: cursor.formatted(.dateTime.month(.wide).year()),
                isFuture: cursor > current
            ))
            guard let next = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
            cursor = next
        }

        navigatorMonthsCache = months
        navigatorMonthsCacheKey = key
        return months
    }

    /// Selects a specific calendar month (normalised to the first of the month).
    func selectMonth(_ month: Date) {
        let calendar = Calendar.current
        selectedMonth = calendar.dateInterval(of: .month, for: month)?.start ?? month
    }

    /// Returns to the current month, clearing any specific-month or preset selection.
    func goToThisMonth() {
        if selectedRange != .thisMonth { selectedRange = .thisMonth }
        selectedMonth = nil
    }

    /// Whether stepping back a month is available (always true in month mode).
    var canGoToPreviousMonth: Bool { isMonthSelection }

    /// Whether stepping forward a month is available. Forward stepping is capped at
    /// the current month — future months (which only ever hold scheduled
    /// transactions) are reachable through the "Specific Month…" picker instead.
    var canGoToNextMonth: Bool {
        let calendar = Calendar.current
        guard let month = displayedMonth,
              let currentMonthStart = calendar.dateInterval(of: .month, for: .now)?.start
        else { return false }
        return month < currentMonthStart
    }

    /// Moves the selection to the previous calendar month.
    func goToPreviousMonth() { stepMonth(by: -1) }

    /// Moves the selection to the next calendar month, clamped to the current month.
    func goToNextMonth() {
        guard canGoToNextMonth else { return }
        stepMonth(by: 1)
    }

    private func stepMonth(by delta: Int) {
        let calendar = Calendar.current
        let base = displayedMonth ?? calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        guard let stepped = calendar.date(byAdding: .month, value: delta, to: base) else { return }
        // Normalise to the first day of the month so the cache key stays stable.
        selectedMonth = calendar.dateInterval(of: .month, for: stepped)?.start ?? stepped
    }
}
