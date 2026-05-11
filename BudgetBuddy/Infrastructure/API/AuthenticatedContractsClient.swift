import BudgetBuddyContracts
import Foundation
import OSLog

nonisolated protocol AuthenticatedContractsClient: Sendable {
    func apiConfiguration() -> BudgetBuddyContractsAPIConfiguration
}

nonisolated final class LiveAuthenticatedContractsClient: AuthenticatedContractsClient, @unchecked Sendable {
    private let authCoordinator: AuthCoordinator
    private let runtimeConfigProvider: @Sendable () -> AppRuntimeConfig

    init(
        authCoordinator: AuthCoordinator,
        runtimeConfigProvider: @escaping @Sendable () -> AppRuntimeConfig
    ) {
        self.authCoordinator = authCoordinator
        self.runtimeConfigProvider = runtimeConfigProvider
    }

    func apiConfiguration() -> BudgetBuddyContractsAPIConfiguration {
        let runtimeConfig = runtimeConfigProvider()
        return BudgetBuddyContractsAPIConfiguration(
            basePath: runtimeConfig.apiBaseURL.absoluteString,
            interceptor: BudgetBuddyAPIInterceptor(authCoordinator: authCoordinator)
        )
    }
}

nonisolated final class BudgetBuddyAPIInterceptor: OpenAPIInterceptor, @unchecked Sendable {
    private let authCoordinator: AuthCoordinator

    init(authCoordinator: AuthCoordinator) {
        self.authCoordinator = authCoordinator
    }

    func intercept<T>(
        urlRequest: URLRequest,
        urlSession: URLSessionProtocol,
        requestBuilder: RequestBuilder<T>,
        completion: @Sendable @escaping (Result<URLRequest, Error>) -> Void
    ) {
        guard requestBuilder.requiresAuthentication else {
            Logger.core.debug("interceptor: request does not require auth, skipping")
            completion(.success(urlRequest))
            return
        }

        Task {
            do {
                let token = try await authCoordinator.validAccessToken()
                var request = urlRequest
                if let token {
                    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                    Logger.core.debug("interceptor: injected bearer token")
                }
                completion(.success(request))
            } catch {
                Logger.core.error("interceptor: failed to get token — \(error)")
                completion(.failure(error))
            }
        }
    }

    func retry<T>(
        urlRequest: URLRequest,
        urlSession: URLSessionProtocol,
        requestBuilder: RequestBuilder<T>,
        data: Data?,
        response: URLResponse?,
        error: Error,
        completion: @Sendable @escaping (OpenAPIInterceptorRetry) -> Void
    ) {
        guard requestBuilder.requiresAuthentication,
              let response = response as? HTTPURLResponse,
              response.statusCode == 401
        else {
            Logger.core.debug("interceptor: retry not needed")
            completion(.dontRetry)
            return
        }

        Logger.core.info("interceptor: 401 received, attempting token refresh")
        Task {
            let refreshed = await authCoordinator.handleUnauthorizedResponse()
            Logger.core.debug("interceptor: retry=\(refreshed)")
            completion(refreshed ? .retry : .dontRetry)
        }
    }
}
