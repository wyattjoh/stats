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
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var diskTimer: Timer?

    /// Shared cadence for CPU, memory and network. Disk uses its own slower timer.
    static let interval: TimeInterval = 5
    static let tolerance: TimeInterval = 1
    static let diskInterval: TimeInterval = 60
    static let diskTolerance: TimeInterval = 5

    /// Samples once immediately, then every `interval` seconds. Safe to call more than once.
    func start() {
        guard timer == nil else { return }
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
}
