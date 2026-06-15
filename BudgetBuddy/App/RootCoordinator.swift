import BudgetBuddyShared
import BudgetBuddyContracts
import FactoryKit
import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class RootCoordinator {
    enum BootstrapPhase: Equatable {
        case launching
        case ready
        case failed(String)
    }

    enum SessionState: Equatable {
        case signedOut
        case signingIn
        case authenticated
        case sessionExpired
        case demo
    }

    enum AppSection: String, CaseIterable, Identifiable {
        case dashboard
        case transactions
        case categories
        case charts
        case settings
        /// The dedicated transaction-search tab (iPhone). Rendered as a separated search
        /// pill via `Tab(role: .search)`; not a sidebar/primary destination.
        case search

        var id: String { rawValue }

        var title: String {
            switch self {
            case .dashboard:
                "Dashboard"
            case .transactions:
                "Transactions"
            case .categories:
                "Categories"
            case .charts:
                "Charts"
            case .settings:
                "Settings"
            case .search:
                "Search"
            }
        }

        var systemImage: String {
            switch self {
            case .dashboard:
                "square.grid.2x2"
            case .transactions:
                "arrow.left.arrow.right"
            case .categories:
                "tag"
            case .charts:
                "chart.bar.xaxis"
            case .settings:
                "gearshape"
            case .search:
                "magnifyingglass"
            }
        }

        /// Primary destinations shown in the iPhone tab bar. Charts is reached from a
        /// button on the Dashboard, Settings from the profile button in the nav bar, and
        /// Search is added separately as a `Tab(role: .search)`, so none appear here.
        static var primary: [AppSection] { allCases.filter { $0 != .charts && $0 != .settings && $0 != .search } }

        /// Sections listed in the iPad/macOS sidebar. Settings is reached from the
        /// nav-bar profile button, and Search is inline on the Transactions screen, so
        /// neither appears as a sidebar row.
        static var sidebar: [AppSection] { allCases.filter { $0 != .settings && $0 != .search } }
    }

    private let bootstrapper: any AppBootstrapping
    private let authCoordinator: AuthCoordinator
    private let runtimeEnvironmentStore: RuntimeEnvironmentStore
    private let categoriesRepository: CategoriesRepository
    private let transactionsRepository: TransactionsRepository
    private let appIntentHandoffStore: AppIntentHandoffStoring
    let connectivityMonitor: ConnectivityMonitor

    private(set) var bootstrapPhase: BootstrapPhase = .launching
    private(set) var sessionState: SessionState = .signedOut
    private(set) var dependencies: AppDependencies?
    var selectedSection: AppSection = .dashboard
    var isPresentingSettings = false
    private(set) var pendingAddTransaction = false
    private(set) var pendingAddTransactionPrefill: AddTransactionPrefill?
    private(set) var pendingDashboardRange: TimeRange? = nil
    private(set) var categoriesDiagnostics: DiagnosticsState = .idle
    private(set) var transactionsDiagnostics: DiagnosticsState = .idle
    private(set) var pendingTransactionsFilters: TransactionsFeatureModel.Filters?

    enum DiagnosticsState: Equatable {
        case idle
        case loading
        case success(summary: String)
        case failure(message: String)
    }

    init(
        bootstrapper: (any AppBootstrapping)? = nil,
        authCoordinator: AuthCoordinator? = nil,
        runtimeEnvironmentStore: RuntimeEnvironmentStore? = nil,
        categoriesRepository: CategoriesRepository? = nil,
        transactionsRepository: TransactionsRepository? = nil,
        appIntentHandoffStore: AppIntentHandoffStoring? = nil,
        connectivityMonitor: ConnectivityMonitor? = nil
    ) {
        self.bootstrapper = bootstrapper ?? AppBootstrapper()
        self.authCoordinator = authCoordinator ?? Container.shared.authCoordinator()
        self.runtimeEnvironmentStore = runtimeEnvironmentStore ?? Container.shared.runtimeEnvironmentStore()
        self.categoriesRepository = categoriesRepository ?? Container.shared.categoriesRepository()
        self.transactionsRepository = transactionsRepository ?? Container.shared.transactionsRepository()
        self.appIntentHandoffStore = appIntentHandoffStore ?? UserDefaultsAppIntentHandoffStore()
        self.connectivityMonitor = connectivityMonitor ?? Container.shared.connectivityMonitor()
    }

    func start() async {
        guard bootstrapPhase == .launching else {
            return
        }

        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--uitesting-demo") {
            enterDemo()
            bootstrapPhase = .ready
            return
        }
        #endif

        Logger.core.debug("rootCoordinator: start")
        connectivityMonitor.startMonitoring()
        do {
            let dependencies = try await bootstrapper.bootstrap()
            self.dependencies = dependencies
            sessionState = mapSessionState(dependencies.initialAuthState)
            bootstrapPhase = .ready
            Logger.core.info("rootCoordinator: bootstrap complete, sessionState=\(String(describing: self.sessionState))")
        } catch {
            Logger.core.error("rootCoordinator: bootstrap failed — \(error)")
            bootstrapPhase = .failed(error.localizedDescription)
        }
    }

    func signIn() async {
        Logger.core.debug("rootCoordinator: signIn")
        sessionState = .signingIn

        do {
            try await authCoordinator.signIn()
            sessionState = .authenticated
            Logger.core.info("rootCoordinator: signIn succeeded")
        } catch {
            Logger.core.error("rootCoordinator: signIn failed — \(error)")
            sessionState = .signedOut
        }
    }

    func signOut() async {
        await authCoordinator.signOut()
        resetSignedInState()
        sessionState = .signedOut
        Logger.core.info("rootCoordinator: signOut")
    }

    func deleteAccount() async throws {
        Logger.core.debug("rootCoordinator: deleteAccount")
        do {
            try await UsersAPI.deleteCurrentUser(
                apiConfiguration: Container.shared.authenticatedContractsClient().apiConfiguration()
            )
        } catch {
            Logger.core.error("rootCoordinator: deleteAccount failed — \(error)")
            throw ErrorMapper().map(error)
        }
        await authCoordinator.signOut()
        resetSignedInState()
        sessionState = .signedOut
        Logger.core.info("rootCoordinator: deleteAccount succeeded")
    }

    func applyRuntimeEnvironmentOverrides(apiBaseURL: String, oidcIssuer: String) async throws {
        try runtimeEnvironmentStore.setOverrides(apiBaseURL: apiBaseURL, oidcIssuer: oidcIssuer)
        try await reloadRuntimeEnvironment(signOut: true)
    }

    func resetRuntimeEnvironmentOverrides() async throws {
        runtimeEnvironmentStore.clearOverrides()
        try await reloadRuntimeEnvironment(signOut: true)
    }

    func runDiagnostics() async {
        categoriesDiagnostics = .loading
        transactionsDiagnostics = .loading

        do {
            let categoriesPage = try await categoriesRepository.fetchFirstPage()
            categoriesDiagnostics = .success(summary: "\(categoriesPage.items.count) categories")
        } catch {
            categoriesDiagnostics = .failure(message: error.localizedDescription)
        }

        do {
            let transactionsPage = try await transactionsRepository.list(query: TransactionListQuery())
            transactionsDiagnostics = .success(summary: "\(transactionsPage.items.count) transactions")
        } catch {
            transactionsDiagnostics = .failure(message: error.localizedDescription)
        }

        Logger.core.debug("rootCoordinator: diagnostics — categories=\(String(describing: self.categoriesDiagnostics)) transactions=\(String(describing: self.transactionsDiagnostics))")
    }

    func handle(_ link: DeepLink) {
        clearPendingNavigationState()

        switch link {
        case .dashboard(let range):
            selectedSection = .dashboard
            pendingDashboardRange = range
        case .transactions:
            selectedSection = .transactions
        case .filteredTransactions(let options):
            pendingTransactionsFilters = TransactionsFeatureModel.Filters(options: options)
            selectedSection = .transactions
        case .addTransaction:
            selectedSection = .transactions
            pendingAddTransaction = true
        case .prefilledAddTransaction(let prefill):
            selectedSection = .transactions
            pendingAddTransactionPrefill = prefill
        }
    }

    func consumePendingAddTransaction() -> Bool {
        defer { pendingAddTransaction = false }
        return pendingAddTransaction
    }

    func consumePendingDashboardRange() -> TimeRange? {
        defer { pendingDashboardRange = nil }
        return pendingDashboardRange
    }

    func consumePendingAddTransactionPrefill() -> AddTransactionPrefill? {
        defer { pendingAddTransactionPrefill = nil }
        return pendingAddTransactionPrefill
    }

    func showTransactions(with filters: TransactionsFeatureModel.Filters) {
        clearPendingNavigationState()
        pendingTransactionsFilters = filters
        selectedSection = .transactions
    }

    func consumePendingTransactionsFilters() -> TransactionsFeatureModel.Filters? {
        defer { pendingTransactionsFilters = nil }
        return pendingTransactionsFilters
    }

    func consumeStagedAppIntentHandoffIfNeeded() {
        guard sessionState == .authenticated || sessionState == .demo else { return }
        guard let handoff = try? appIntentHandoffStore.load() else { return }
        appIntentHandoffStore.clear()

        switch handoff {
        case .openDashboard(let range):
            handle(.dashboard(range: range))
        case .openTransactions(let options):
            handle(options.isEmpty ? .transactions : .filteredTransactions(options))
        case .addTransaction(let prefill):
            handle(prefill.isEmpty ? .addTransaction : .prefilledAddTransaction(prefill))
        }
    }

    private func mapSessionState(_ authState: AuthState) -> SessionState {
        switch authState {
        case .signedOut:
            .signedOut
        case .signingIn:
            .signingIn
        case .signedIn:
            .authenticated
        case .sessionExpired:
            .sessionExpired
        }
    }

    private func reloadRuntimeEnvironment(signOut: Bool) async throws {
        let config = try runtimeEnvironmentStore.load()
        Container.shared.appRuntimeConfig.register { config }
        await authCoordinator.configure(with: config)

        if signOut {
            await authCoordinator.signOut()
            resetSignedInState()
            sessionState = .signedOut
        } else {
            sessionState = mapSessionState(await authCoordinator.state)
        }

        let authState: AuthState = signOut ? .signedOut : await authCoordinator.state
        dependencies = AppDependencies.bootstrap(config: config, initialAuthState: authState)
    }

    #if DEBUG
    func enterDemo() {
        Container.registerMocks()
        sessionState = .demo
        Logger.core.info("rootCoordinator: entered demo mode")
    }

    func exitDemo() {
        Container.shared.categoriesRepository.reset()
        Container.shared.transactionsRepository.reset()
        Container.shared.dashboardRepository.reset()
        Container.shared.connectivityMonitor.reset()
        Container.shared.userPreferencesRepository.reset()
        Container.shared.userPreferencesStore.reset()
        resetSignedInState()
        sessionState = .signedOut
        Logger.core.info("rootCoordinator: exited demo mode")
    }
    #endif

    private func resetSignedInState() {
        selectedSection = .dashboard
        categoriesDiagnostics = .idle
        transactionsDiagnostics = .idle
        clearPendingNavigationState()
    }

    private func clearPendingNavigationState() {
        pendingTransactionsFilters = nil
        pendingAddTransaction = false
        pendingAddTransactionPrefill = nil
        pendingDashboardRange = nil
    }
}
