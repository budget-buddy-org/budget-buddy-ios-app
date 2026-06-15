import FactoryKit
import Foundation

extension Container {
    var configService: Factory<ConfigService> {
        self { BundleConfigService() as ConfigService }.singleton
    }

    var runtimeEnvironmentStore: Factory<RuntimeEnvironmentStore> {
        self {
            UserDefaultsRuntimeEnvironmentStore(
                defaults: .standard,
                configService: self.configService()
            ) as RuntimeEnvironmentStore
        }
        .singleton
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
                return try self.runtimeEnvironmentStore().load()
            } catch {
                return .placeholder
            }
        }
        .singleton
    }

    var authenticatedContractsClient: Factory<AuthenticatedContractsClient> {
        self {
            LiveAuthenticatedContractsClient(
                authCoordinator: self.authCoordinator(),
                runtimeConfigProvider: { self.appRuntimeConfig() }
            ) as AuthenticatedContractsClient
        }
        .singleton
    }

    var categoriesRepository: Factory<CategoriesRepository> {
        self { LiveCategoriesRepository(client: self.authenticatedContractsClient()) as CategoriesRepository }.singleton
    }

    /// Single source of truth for the category collection, shared by the Categories tab and the
    /// transaction editor's picker so edits propagate everywhere (see `CategoryStore`).
    var categoryStore: Factory<CategoryStore> {
        self { CategoryStore(repository: self.categoriesRepository()) }.singleton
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

    var userPreferencesRepository: Factory<UserPreferencesRepository> {
        self { LiveUserPreferencesRepository(client: self.authenticatedContractsClient()) as UserPreferencesRepository }.singleton
    }

    var userPreferencesStore: Factory<UserPreferencesStore> {
        self { UserPreferencesStore() }.singleton
    }

    var connectivityMonitor: Factory<ConnectivityMonitor> {
        self { NWConnectivityMonitor() as ConnectivityMonitor }.singleton
    }

    var biometricService: Factory<BiometricService> {
        self { LiveBiometricService() as BiometricService }.singleton
    }

    var appLockPreferences: Factory<AppLockPreferences> {
        self { UserDefaultsAppLockPreferences() as AppLockPreferences }.singleton
    }
}
