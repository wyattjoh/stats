import Foundation

/// Raw cumulative byte counters for one network interface. Plain counters from the reader.
struct NetworkCounters: Equatable, Sendable {
    var interface: String
    var received: UInt64
    var sent: UInt64
}

/// Throughput of one interface between two samples, in bytes per second.
struct NetworkRate: Equatable, Sendable {
    var interface: String
    var receivedPerSecond: Double
    var sentPerSecond: Double
}

/// What the network field shows.
enum NetworkReading: Equatable, Sendable {
    /// No default route.
    case offline
    /// An interface is measured but there is no baseline yet (first sample, or the baseline was reset).
    case measuring(interface: String?)
    case rate(NetworkRate)

    var receivedPerSecond: Double? {
        guard case .rate(let rate) = self else { return nil }
        return rate.receivedPerSecond
    }

    var sentPerSecond: Double? {
        guard case .rate(let rate) = self else { return nil }
        return rate.sentPerSecond
    }

    /// Diffs two consecutive samples taken `elapsed` seconds apart on a monotonic clock.
    /// No current counters means offline. Without a usable baseline the result is `.measuring`
    /// instead of a rate: no previous sample, a different interface, a counter that went backwards,
    /// or no elapsed time.
    static func between(
        _ previous: NetworkCounters?, _ current: NetworkCounters?, elapsed: TimeInterval
    ) -> NetworkReading {
        guard let current else { return .offline }
        guard
            let previous, previous.interface == current.interface, elapsed > 0,
            current.received >= previous.received, current.sent >= previous.sent
        else { return .measuring(interface: current.interface) }

        return .rate(
            NetworkRate(
                interface: current.interface,
                receivedPerSecond: Double(current.received - previous.received) / elapsed,
                sentPerSecond: Double(current.sent - previous.sent) / elapsed
            ))
    }
}

enum NetworkInterface {
    /// The interface to measure: the first available interface of a satisfied path.
    /// An unsatisfied path, or one with no interfaces, is offline (nil).
    static func measured(isSatisfied: Bool, availableNames: [String]) -> String? {
        guard isSatisfied else { return nil }
        return availableNames.first
    }
}
