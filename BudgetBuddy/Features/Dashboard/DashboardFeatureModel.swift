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
    private var cache: [TimeRange: DashboardSummary] = [:]

    /// Changing the range loads the new period. The setter drives loading (mirrors
    /// `ChartsFeatureModel`) so the view needs only a single first-load `.task`,
    /// which removes the launch double-load that the old separate range `.task` +
    /// restore `.task` produced.
    var selectedRange: TimeRange = .thisMonth {
        didSet {
            guard oldValue != selectedRange else { return }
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

    /// Shows any cached summary for the current range immediately, then revalidates
    /// quietly in the background; falls back to a skeleton-fronted load when the
    /// range hasn't been seen yet.
    private func loadForCurrentRange() async {
        if let cached = cache[selectedRange] {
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
        // Pin the range for this fetch. Range changes spawn their own (uncancelled)
        // load tasks, so a slow in-flight request can resolve after the user has
        // moved on — the `range == selectedRange` guards below drop those stale
        // results instead of writing one period's data under another.
        let range = selectedRange
        Logger.ui.debug("dashboard: reload range=\(range.rawValue) silent=\(silent)")
        if !silent {
            summary = nil
            viewState = .loading
        }
        do {
            let result = try await repository.fetchSummary(in: range.interval())
            cache[range] = result
            guard range == selectedRange else { return }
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
            guard range == selectedRange else { return }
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
}
