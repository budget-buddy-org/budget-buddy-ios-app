import FactoryKit
import Foundation
import Observation
import OSLog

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
    var selectedMonth: DateComponents = DashboardFeatureModel.currentMonth()

    init(repository: DashboardRepository? = nil) {
        self.repository = repository ?? Container.shared.dashboardRepository()
    }

    private static func currentMonth() -> DateComponents {
        Calendar.current.dateComponents([.year, .month], from: .now)
    }

    func loadIfNeeded() async {
        guard viewState == .idle else {
            Logger.UI.debug("dashboard: loadIfNeeded skipped, state=\(String(describing: self.viewState))")
            return
        }
        await reload()
    }

    func reload() async {
        Logger.UI.debug("dashboard: reload month=\(String(describing: self.selectedMonth))")
        viewState = .loading
        do {
            guard let year = selectedMonth.year, let month = selectedMonth.month else { return }
            let result = try await repository.fetchSummary(year: year, month: month)
            summary = result
            viewState = result.breakdowns.isEmpty ? .empty : .loaded
            Logger.UI.debug("dashboard: loaded summary")
        } catch {
            Logger.UI.error("dashboard: reload error — \(error)")
            summary = nil
            viewState = .error((error as? AppError) ?? .transport(error.localizedDescription))
        }
    }

    func refresh() async {
        isRefreshing = true
        defer { isRefreshing = false }
        await reload()
    }

    func monthChanged() {
        Logger.UI.debug("dashboard: month changed to \(String(describing: self.selectedMonth))")
        viewState = .idle
        summary = nil
    }
}
