import AppKit
import Observation

/// Combines the latest metrics with the user's thresholds and alert delay into the level of each
/// metric: runs the flash timer only while something is critical, and hands newly reached levels to
/// the notifier.
@Observable
@MainActor
final class AlertMonitor {
    /// Alternates while a metric is critical; stays true otherwise, and with Reduce Motion on.
    private(set) var isFlashLit = true
    private var levels: [AlertMetric: AlertLevel] = [:]

    @ObservationIgnored private let store: MetricsStore
    @ObservationIgnored private let settings: AlertSettings
    /// nil turns notifications off (unit tests).
    @ObservationIgnored private let notifier: AlertNotifier?
    @ObservationIgnored private var sustained: [AlertMetric: SustainedAlert] = [:]
    @ObservationIgnored private var histories: [AlertMetric: AlertHistory] = [:]
    @ObservationIgnored private var flashTimer: Timer?
    @ObservationIgnored private var delayTimer: Timer?

    /// One flash per second, well under the three per second that can trigger seizures.
    private static let flashInterval: TimeInterval = 0.5

    init(store: MetricsStore, settings: AlertSettings, notifier: AlertNotifier?) {
        self.store = store
        self.settings = settings
        self.notifier = notifier
    }

    func level(of metric: AlertMetric) -> AlertLevel {
        levels[metric] ?? .normal
    }

    /// Updates every level now, and again whenever a metric or a setting changes.
    func start() {
        // Only the inputs are read in here: tracking `levels`, which evaluate() writes, would loop.
        withObservationTracking {
            _ = settings.delay
            for metric in AlertMetric.allCases {
                _ = settings[metric]
                _ = store.percent(of: metric)
            }
        } onChange: { [weak self] in
            Task { @MainActor in self?.start() }
        }
        evaluate()
    }

    private func evaluate() {
        let now = ContinuousClock.now
        let delay = settings.delay.duration
        var newLevels: [AlertMetric: AlertLevel] = [:]
        var waits: [Duration] = []
        for metric in AlertMetric.allCases {
            let momentary = settings[metric].level(for: store.percent(of: metric))
            let update = sustained[metric, default: .init()].update(momentary, delay: delay, now: now)
            newLevels[metric] = update.level
            if let wait = update.dueIn { waits.append(wait) }
            if histories[metric, default: .init()].shouldAnnounce(update.level, now: now), settings[metric].notifies {
                notifier?.post(metric, level: update.level, percent: store.percent(of: metric))
            }
        }
        if newLevels != levels { levels = newLevels }
        setFlashing(newLevels.values.contains(.critical))
        scheduleEvaluation(after: waits.min())
    }

    /// A level that is waiting out the delay is due even if no metric changes in the meantime.
    private func scheduleEvaluation(after wait: Duration?) {
        delayTimer?.invalidate()
        delayTimer = nil
        guard let wait else { return }
        let timer = Timer(timeInterval: wait / .seconds(1), repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.evaluate() }
        }
        RunLoop.main.add(timer, forMode: .common)
        delayTimer = timer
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
