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

    @ObservationIgnored private var previousCPUTicks: CPUTicks?
    @ObservationIgnored private var timer: Timer?

    /// Shared cadence for CPU, memory and network. Disk will use its own slower timer.
    static let interval: TimeInterval = 5
    static let tolerance: TimeInterval = 1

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
}
