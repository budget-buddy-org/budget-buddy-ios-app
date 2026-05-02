import BudgetBuddyContracts
import Foundation

nonisolated protocol AuthenticatedContractsClient: Sendable {
    func apiConfiguration() -> BudgetBuddyContractsAPIConfiguration
}

nonisolated final class LiveAuthenticatedContractsClient: AuthenticatedContractsClient, @unchecked Sendable {
    private let configuration: BudgetBuddyContractsAPIConfiguration

    init(authCoordinator: AuthCoordinator, runtimeConfig: AppRuntimeConfig) {
        self.configuration = BudgetBuddyContractsAPIConfiguration(
            basePath: runtimeConfig.apiBaseURL.absoluteString,
            interceptor: BudgetBuddyAPIInterceptor(authCoordinator: authCoordinator)
        )
    }

    func apiConfiguration() -> BudgetBuddyContractsAPIConfiguration {
        configuration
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
            completion(.success(urlRequest))
            return
        }

        Task {
            do {
                let token = try await authCoordinator.validAccessToken()
                var request = urlRequest
                if let token {
                    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                }
                completion(.success(request))
            } catch {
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
            completion(.dontRetry)
            return
        }

        Task {
            let refreshed = await authCoordinator.handleUnauthorizedResponse()
            completion(refreshed ? .retry : .dontRetry)
        }
    }
}
