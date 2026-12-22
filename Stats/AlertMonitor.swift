import AppKit
import Observation

/// Combines the latest metrics with the user's thresholds, and runs the flash timer only while
/// something is critical.
@Observable
@MainActor
final class AlertMonitor {
    /// Alternates while a metric is critical; stays true otherwise, and with Reduce Motion on.
    private(set) var isFlashLit = true

    @ObservationIgnored private let store: MetricsStore
    @ObservationIgnored private let settings: AlertSettings
    @ObservationIgnored private var flashTimer: Timer?

    /// One flash per second, well under the three per second that can trigger seizures.
    private static let flashInterval: TimeInterval = 0.5

    init(store: MetricsStore, settings: AlertSettings) {
        self.store = store
        self.settings = settings
    }

    func level(of metric: AlertMetric) -> AlertLevel {
        settings[metric].level(for: store.percent(of: metric))
    }

    /// Starts or stops flashing now, and again whenever a metric or threshold changes.
    func start() {
        let isCritical = withObservationTracking {
            // Reads every metric (no early exit), so a change to any of them is observed.
            AlertMetric.allCases.map(level(of:)).contains(.critical)
        } onChange: { [weak self] in
            Task { @MainActor in self?.start() }
        }
        setFlashing(isCritical)
    }

    private func setFlashing(_ flashing: Bool) {
        guard flashing != (flashTimer != nil) else { return }
        guard flashing else {
            flashTimer?.invalidate()
            flashTimer = nil
            isFlashLit = true
            return
        }
        let timer = Timer(timeInterval: Self.flashInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.flash() }
        }
        // .common keeps it flashing while the menu is open (event-tracking run loop mode).
        RunLoop.main.add(timer, forMode: .common)
        flashTimer = timer
    }

    private func flash() {
        isFlashLit = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || !isFlashLit
    }
}
