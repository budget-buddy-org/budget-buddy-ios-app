import OSLog

extension Logger {
    private nonisolated static let subsystem = Bundle.main.bundleIdentifier!

    nonisolated static let core = Logger(subsystem: subsystem, category: "Core")
    nonisolated static let ui = Logger(subsystem: subsystem, category: "UI")
}
