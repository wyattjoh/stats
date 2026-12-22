import AppKit
import Observation

/// Combines the latest metrics with the user's thresholds, and runs the pulse timer only while
/// something is critical.
@Observable
@MainActor
final class AlertMonitor {
    /// How light the critical red is right now, from 0 (deep) to 1 (light). Pulses while a metric is
    /// critical; stays 0 otherwise, and with Reduce Motion on.
    private(set) var pulse = 0.0

    @ObservationIgnored private let store: MetricsStore
    @ObservationIgnored private let settings: AlertSettings
    @ObservationIgnored private var pulseTimer: Timer?

    /// Eight frames per second. Each new image makes AppKit redraw the status item on every display,
    /// which dominates the CPU cost (caching the images would not help), so this is only as fast as
    /// the fade needs.
    private static let frameInterval: TimeInterval = 1.0 / 8

    init(store: MetricsStore, settings: AlertSettings) {
        self.store = store
        self.settings = settings
    }

    func level(of metric: AlertMetric) -> AlertLevel {
        settings[metric].level(for: store.percent(of: metric))
    }

    /// Starts or stops pulsing now, and again whenever a metric or threshold changes.
    func start() {
        let isCritical = withObservationTracking {
            // Reads every metric (no early exit), so a change to any of them is observed.
            AlertMetric.allCases.map(level(of:)).contains(.critical)
        } onChange: { [weak self] in
            Task { @MainActor in self?.start() }
        }
        setPulsing(isCritical)
    }

    private func setPulsing(_ pulsing: Bool) {
        guard pulsing != (pulseTimer != nil) else { return }
        guard pulsing else {
            pulseTimer?.invalidate()
            pulseTimer = nil
            pulse = 0
            return
        }
        let start = Date.now
        let timer = Timer(timeInterval: Self.frameInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updatePulse(elapsed: Date.now.timeIntervalSince(start)) }
        }
        // .common keeps it pulsing while the menu is open (event-tracking run loop mode).
        RunLoop.main.add(timer, forMode: .common)
        pulseTimer = timer
    }

    private func updatePulse(elapsed: TimeInterval) {
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let next = reduceMotion ? 0 : AlertPulse.lightness(at: elapsed)
        // Skips a redraw of the label when nothing changed.
        guard next != pulse else { return }
        pulse = next
    }
}
