import Foundation
import Network
import os

/// Tracks the interface carrying the current path with `NWPathMonitor` (no entitlement needed).
/// `onChange` runs on the monitor's queue for the first report and whenever the measured
/// interface name changes.
final class NetworkPathMonitor: Sendable {
    private struct State {
        var hasReported = false
        var interface: String?
    }

    private let monitor = NWPathMonitor()
    private let state = OSAllocatedUnfairLock(initialState: State())

    /// False until the monitor has delivered its first path; `interface` is meaningless before that.
    var hasReported: Bool { state.withLock { $0.hasReported } }

    /// The measured interface, or nil while offline.
    var interface: String? { state.withLock { $0.interface } }

    init(onChange: @escaping @Sendable () -> Void) {
        monitor.pathUpdateHandler = { [state] path in
            let name = NetworkInterface.measured(
                isSatisfied: path.status == .satisfied,
                availableNames: path.availableInterfaces.map(\.name))
            let changed = state.withLock { current -> Bool in
                defer { current = State(hasReported: true, interface: name) }
                return !current.hasReported || current.interface != name
            }
            if changed { onChange() }
        }
        monitor.start(queue: DispatchQueue(label: "com.wyattjoh.stats.network-path"))
    }

    deinit {
        monitor.cancel()
    }
}
