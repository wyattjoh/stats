import Foundation
import Observation

/// The single owner of metric state and the shared sampling timer. Views read it; nothing else holds metric state.
///
/// To add a metric: add a latest-value property and a `sample<Metric>()` method, then call it from `sample()`.
@Observable
@MainActor
final class MetricsStore {
    /// Latest CPU usage; nil until two samples exist.
    private(set) var cpu: CPUUsage?

    /// Latest memory usage; nil until the first successful read, and the last value is kept if a later read fails.
    private(set) var memory: MemoryUsage?

    /// Latest boot volume usage; nil until the first successful read.
    private(set) var disk: DiskUsage?

    @ObservationIgnored private var previousCPUTicks: CPUTicks?

    /// Latest network reading: offline, measuring (no baseline yet), or a rate.
    private(set) var network: NetworkReading = .measuring(interface: nil)

    @ObservationIgnored private var previousNetwork: NetworkCounters?
    @ObservationIgnored private var previousNetworkTime: ContinuousClock.Instant?
    @ObservationIgnored private var pathMonitor: NetworkPathMonitor?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var diskTimer: Timer?

    /// Shared cadence for CPU, memory and network. Disk uses its own slower timer.
    static let interval: TimeInterval = 5
    static let tolerance: TimeInterval = 1
    static let diskInterval: TimeInterval = 60
    static let diskTolerance: TimeInterval = 5
    /// Samples of the same interface closer together than this are skipped.
    private static let minimumNetworkGap: Duration = .seconds(1)

    /// Samples once immediately, then every `interval` seconds. Safe to call more than once.
    func start() {
        guard timer == nil else { return }
        // Switch to a new interface or go offline right away instead of waiting for the next tick.
        pathMonitor = NetworkPathMonitor { [weak self] in
            Task { @MainActor in self?.sampleNetwork() }
        }
        sample()
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sample() }
        }
        timer.tolerance = Self.tolerance
        // .common keeps the timer firing while the menu is open (event-tracking run loop mode).
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        sampleDisk()
        let diskTimer = Timer(timeInterval: Self.diskInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sampleDisk() }
        }
        diskTimer.tolerance = Self.diskTolerance
        RunLoop.main.add(diskTimer, forMode: .common)
        self.diskTimer = diskTimer
    }

    /// One shared sampling pass. Each metric's `sample<Metric>()` is called from here.
    func sample() {
        sampleCPU()
        sampleMemory()
        sampleNetwork()
    }

    private func sampleCPU() {
        guard let ticks = CPUReader.read() else { return }
        cpu = CPUUsage.between(previousCPUTicks, ticks)
        previousCPUTicks = ticks
    }

    private func sampleMemory() {
        guard let snapshot = MemoryReader.read() else { return }
        memory = MemoryUsage(snapshot)
    }

    /// Runs on its own 60 s timer, not from `sample()`.
    private func sampleDisk() {
        guard let capacity = DiskReader.read() else { return }
        disk = DiskUsage(totalBytes: capacity.total, availableBytes: capacity.available)
    }

    /// Reads the counters of the interface carrying the default route. The baseline is dropped
    /// while offline, so coming back online shows the placeholder for one cycle.
    private func sampleNetwork() {
        // The first path report triggers a sample; before it there is no interface to read.
        guard let pathMonitor, pathMonitor.hasReported else { return }
        let interface = pathMonitor.interface
        let now = ContinuousClock.now
        // A path-change sample can land right next to a timer tick; dividing by a few
        // milliseconds would show a spike, so keep the old baseline unless the interface changed.
        if let interface, let previousNetworkTime, interface == previousNetwork?.interface,
            now - previousNetworkTime < Self.minimumNetworkGap
        {
            return
        }
        let counters = interface.flatMap(NetworkReader.read(interface:))
        let elapsed = previousNetworkTime.map { (now - $0) / .seconds(1) } ?? 0
        // An interface that cannot be read right now is still a connection, not "Offline".
        network =
            interface != nil && counters == nil
            ? .measuring(interface: interface)
            : NetworkReading.between(previousNetwork, counters, elapsed: elapsed)
        previousNetwork = counters
        previousNetworkTime = now
    }
}
