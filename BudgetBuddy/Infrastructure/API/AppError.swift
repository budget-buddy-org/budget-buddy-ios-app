import BudgetBuddyContracts
import Foundation

nonisolated enum AppError: Error, LocalizedError, Sendable, Equatable {
    case configuration(String)
    case authentication(String)
    case unauthorized
    case problem(Problem)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .configuration(let message), .authentication(let message), .transport(let message):
            message
        case .unauthorized:
            "Unauthorized request."
        case .problem(let problem):
            problem.detail ?? problem.title
        }
    }
}

extension AppError {
    static func from(_ error: Error) -> AppError {
        (error as? AppError) ?? .transport(error.localizedDescription)
    }

    var isTransport: Bool {
        if case .transport = self { return true }
        return false
    }
}

nonisolated struct ErrorMapper {
    func map(_ error: Error) -> AppError {
        guard let error = error as? ErrorResponse else {
            return .transport(error.localizedDescription)
        }

        switch error {
        case .error(let statusCode, let data, _, let underlyingError):
            if statusCode == 401 {
                return .unauthorized
            }
            if let data, let problem = try? JSONDecoder().decode(Problem.self, from: data) {
                return .problem(problem)
            }
            return .transport(underlyingError.localizedDescription)
        }
    }
}
