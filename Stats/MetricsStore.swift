import Foundation
import Observation

/// The single owner of metric state and the sampling timers. Views read it; nothing else holds metric state.
/// `start()` samples every metric once, starts the network path monitor and schedules the timers.
@Observable
@MainActor
final class MetricsStore {
    /// Latest CPU usage; nil until two samples exist.
    private(set) var cpu: CPUUsage?

    /// Latest memory usage; nil until the first successful read, and the last value is kept if a later read fails.
    private(set) var memory: MemoryUsage?

    /// Latest boot volume usage; nil until the first successful read.
    private(set) var disk: DiskUsage?

    /// Latest network reading: offline, measuring (no baseline yet), or a rate.
    private(set) var network: NetworkReading = .measuring(interface: nil)

    /// The latest 0-100 value of a metric that can raise alerts; nil while it has no reading.
    func percent(of metric: AlertMetric) -> Double? {
        switch metric {
        case .cpu: cpu?.percent
        case .memory: memory?.percent
        case .disk: disk?.percent
        }
    }

    @ObservationIgnored private var previousCPUTicks: CPUTicks?
    @ObservationIgnored private var networkBaseline: NetworkBaseline?
    @ObservationIgnored private var pathMonitor: NetworkPathMonitor?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var diskTimer: Timer?

    /// Shared cadence for CPU, memory and network. Disk uses its own slower timer.
    private static let sampleInterval: TimeInterval = 5
    private static let sampleTolerance: TimeInterval = 1
    private static let diskInterval: TimeInterval = 60
    private static let diskTolerance: TimeInterval = 5

    /// Samples once immediately, then on the timers. Safe to call more than once.
    func start() {
        guard timer == nil else { return }
        // Switch to a new interface or go offline right away instead of waiting for the next tick.
        pathMonitor = NetworkPathMonitor { [weak self] in
            Task { @MainActor in self?.sampleNetwork() }
        }
        sample()
        timer = schedule(every: Self.sampleInterval, tolerance: Self.sampleTolerance) { $0.sample() }
        sampleDisk()
        diskTimer = schedule(every: Self.diskInterval, tolerance: Self.diskTolerance) { $0.sampleDisk() }
    }

    private func schedule(
        every interval: TimeInterval, tolerance: TimeInterval,
        _ action: @escaping @MainActor (MetricsStore) -> Void
    ) -> Timer {
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self { action(self) }
            }
        }
        timer.tolerance = tolerance
        // .common keeps timers firing while the menu is open (event-tracking run loop mode).
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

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

    private func sampleDisk() {
        guard let capacity = DiskReader.read() else { return }
        disk = DiskUsage(totalBytes: capacity.total, availableBytes: capacity.available)
    }

    /// Reads the counters of the interface carrying the default route; `NetworkSampling` decides what to show.
    private func sampleNetwork() {
        // The first path report triggers a sample; before it there is no interface to read.
        guard let path = pathMonitor?.current, path.hasReported else { return }
        guard
            let update = NetworkSampling.next(
                interface: path.interface, previous: networkBaseline, now: .now,
                read: NetworkReader.read(interface:))
        else { return }
        network = update.reading
        networkBaseline = update.baseline
    }
}
