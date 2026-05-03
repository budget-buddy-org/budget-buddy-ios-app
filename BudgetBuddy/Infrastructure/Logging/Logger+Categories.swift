import OSLog

extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier!

    static let core = Logger(subsystem: subsystem, category: "Core")
    static let UI   = Logger(subsystem: subsystem, category: "UI")
}
