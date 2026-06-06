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
    var selectedRange: TimeRange = .thisMonth

    init(repository: DashboardRepository? = nil) {
        self.repository = repository ?? Container.shared.dashboardRepository()
    }

    func loadIfNeeded() async {
        guard viewState == .idle else {
            Logger.ui.debug("dashboard: loadIfNeeded skipped, state=\(String(describing: self.viewState))")
            return
        }
        await reload()
    }

    func reload() async {
        Logger.ui.debug("dashboard: reload range=\(self.selectedRange.rawValue)")
        viewState = .loading
        do {
            let result = try await repository.fetchSummary(in: selectedRange.interval())
            summary = result
            viewState = result.breakdowns.isEmpty ? .empty : .loaded
            Logger.ui.debug("dashboard: loaded summary")
            let range = selectedRange
            Task.detached(priority: .utility) {
                let snapshot = WidgetSnapshot(result)
                try? WidgetSnapshotStore.save(snapshot)
                try? WidgetSnapshotStore.save(snapshot, for: range)
                await WidgetCenter.shared.reloadAllTimelines()
            }
        } catch {
            Logger.ui.error("dashboard: reload error — \(error)")
            summary = nil
            viewState = .error((error as? AppError) ?? .transport(error.localizedDescription))
        }
    }

    func refresh() async {
        isRefreshing = true
        defer { isRefreshing = false }
        await reload()
    }

    func rangeChanged() {
        Logger.ui.debug("dashboard: range changed to \(self.selectedRange.rawValue)")
        viewState = .idle
        summary = nil
    }
}
