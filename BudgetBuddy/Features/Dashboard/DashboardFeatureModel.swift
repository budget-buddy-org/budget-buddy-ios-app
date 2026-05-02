import FactoryKit
import Foundation
import Observation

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
        guard viewState == .idle else { return }
        await reload()
    }

    func reload() async {
        viewState = .loading
        do {
            guard let year = selectedMonth.year, let month = selectedMonth.month else { return }
            let result = try await repository.fetchSummary(year: year, month: month)
            summary = result
            viewState = result.breakdowns.isEmpty ? .empty : .loaded
        } catch {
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
        viewState = .idle
        summary = nil
    }
}
