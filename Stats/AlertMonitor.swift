import AppKit
import Observation

/// Combines the latest metrics with the user's thresholds: runs the flash timer only while something
/// is critical, and hands newly reached levels to the notifier.
@Observable
@MainActor
final class AlertMonitor {
    /// Alternates while a metric is critical; stays true otherwise, and with Reduce Motion on.
    private(set) var isFlashLit = true

    @ObservationIgnored private let store: MetricsStore
    @ObservationIgnored private let settings: AlertSettings
    /// nil turns notifications off (unit tests).
    @ObservationIgnored private let notifier: AlertNotifier?
    @ObservationIgnored private var histories: [AlertMetric: AlertHistory] = [:]
    @ObservationIgnored private var flashTimer: Timer?

    /// One flash per second, well under the three per second that can trigger seizures.
    private static let flashInterval: TimeInterval = 0.5

    init(store: MetricsStore, settings: AlertSettings, notifier: AlertNotifier?) {
        self.store = store
        self.settings = settings
        self.notifier = notifier
    }

    func level(of metric: AlertMetric) -> AlertLevel {
        settings[metric].level(for: store.percent(of: metric))
    }

    /// Updates flashing and notifications now, and again whenever a metric or threshold changes.
    func start() {
        let levels = withObservationTracking {
            AlertMetric.allCases.map { ($0, level(of: $0)) }
        } onChange: { [weak self] in
            Task { @MainActor in self?.start() }
        }
        setFlashing(levels.contains { $0.1 == .critical })
        for (metric, level) in levels where histories[metric, default: .init()].shouldAnnounce(level, now: .now) {
            guard settings[metric].notifies else { continue }
            notifier?.post(metric, level: level, percent: store.percent(of: metric))
        }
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
