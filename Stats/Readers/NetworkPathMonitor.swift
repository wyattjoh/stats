import Foundation
import Network
import os

/// Tracks the interface carrying the current path with `NWPathMonitor` (no entitlement needed).
/// `onChange` runs on the monitor's queue for the first report and whenever the measured
/// interface name changes.
final class NetworkPathMonitor: Sendable {
    struct State {
        /// False until the monitor has delivered its first path; `interface` is meaningless before that.
        var hasReported = false
        /// The measured interface, or nil while offline.
        var interface: String?
    }

    private let monitor = NWPathMonitor()
    private let state = OSAllocatedUnfairLock(initialState: State())

    /// The state at one instant, read under a single lock.
    var current: State { state.withLock { $0 } }

    init(onChange: @escaping @Sendable () -> Void) {
        monitor.pathUpdateHandler = { [state] path in
            let name = NetworkInterface.toMeasure(
                isSatisfied: path.status == .satisfied,
                availableNames: path.availableInterfaces.map(\.name))
            let changed = state.withLock { current -> Bool in
                let changed = !current.hasReported || current.interface != name
                current = State(hasReported: true, interface: name)
                return changed
            }
            if changed { onChange() }
        }
        monitor.start(queue: DispatchQueue(label: "com.wyattjoh.stats.network-path"))
    }

    deinit {
        monitor.cancel()
    }
}
