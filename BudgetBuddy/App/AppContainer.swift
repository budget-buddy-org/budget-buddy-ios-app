import FactoryKit
import Foundation

extension Container {
    var configService: Factory<ConfigService> {
        self { BundleConfigService() as ConfigService }.singleton
    }

    var tokenStore: Factory<TokenStore> {
        self { KeychainTokenStore() as TokenStore }.singleton
    }

    var authCoordinator: Factory<AuthCoordinator> {
        self { OIDCAuthCoordinator(tokenStore: self.tokenStore()) as AuthCoordinator }.singleton
    }

    var appRuntimeConfig: Factory<AppRuntimeConfig> {
        self {
            do {
                return try self.configService().load()
            } catch {
                return AppRuntimeConfig(
                    apiBaseURL: URL(string: "http://localhost:8080")!,
                    oidcIssuer: URL(string: "http://localhost:8080/realms/budget-buddy")!,
                    oidcClientID: "budget-buddy-native",
                    oidcScopes: "openid profile email offline_access",
                    callbackScheme: "budgetbuddy"
                )
            }
        }
        .singleton
    }

    var authenticatedContractsClient: Factory<AuthenticatedContractsClient> {
        self {
            LiveAuthenticatedContractsClient(
                authCoordinator: self.authCoordinator(),
                runtimeConfig: self.appRuntimeConfig()
            ) as AuthenticatedContractsClient
        }
        .singleton
    }

    var categoriesRepository: Factory<CategoriesRepository> {
        self { LiveCategoriesRepository(client: self.authenticatedContractsClient()) as CategoriesRepository }.singleton
    }

    var transactionsRepository: Factory<TransactionsRepository> {
        self { LiveTransactionsRepository(client: self.authenticatedContractsClient()) as TransactionsRepository }.singleton
    }

    var dashboardRepository: Factory<DashboardRepository> {
        self {
            LiveDashboardRepository(
                transactionsRepository: self.transactionsRepository(),
                categoriesRepository: self.categoriesRepository()
            ) as DashboardRepository
        }
        .singleton
    }

    var preferencesStore: Factory<PreferencesStore> {
        self { UserDefaultsPreferencesStore() as PreferencesStore }.singleton
    }

    var connectivityMonitor: Factory<ConnectivityMonitor> {
        self { NWConnectivityMonitor() as ConnectivityMonitor }.singleton
    }
}
