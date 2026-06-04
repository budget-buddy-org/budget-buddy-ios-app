import Foundation
import Network
import Observation

protocol ConnectivityMonitor: AnyObject, Sendable {
    var isConnected: Bool { get }
    func startMonitoring()
    func stopMonitoring()
}

@Observable
final class NWConnectivityMonitor: ConnectivityMonitor {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "connectivity", qos: .utility)

    @MainActor private(set) var isConnected: Bool = true

    nonisolated init() {
        // no-op: declared only to provide a nonisolated initializer; the @Observable
        // macro would otherwise synthesize a MainActor-isolated one.
    }

    nonisolated func startMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            Task { @MainActor [weak self] in
                self?.isConnected = connected
            }
        }
        monitor.start(queue: queue)
    }

    nonisolated func stopMonitoring() {
        monitor.cancel()
    }
}
