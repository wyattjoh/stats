import Foundation
import Testing

@testable import Stats

@Suite("Alert levels from thresholds")
struct AlertThresholdsTests {
    private let thresholds = AlertThresholds(warningPercent: 80, criticalPercent: 90)

    @Test(
        "a level is reached when the displayed (rounded) percentage reaches it",
        arguments: [
            (0.0, AlertLevel.normal), (79.4, .normal), (79.5, .warning), (80, .warning),
            (89.4, .warning), (89.5, .critical), (90, .critical), (100, .critical),
        ])
    func levels(percent: Double, expected: AlertLevel) {
        #expect(thresholds.level(for: percent) == expected)
    }

    @Test("no reading is normal")
    func noReading() {
        #expect(thresholds.level(for: nil) == .normal)
    }

    @Test("a disabled level is skipped, and the other still applies")
    func disabledLevels() {
        let warningOnly = AlertThresholds(warningPercent: 80, criticalPercent: 90, criticalEnabled: false)
        #expect(warningOnly.level(for: 100) == .warning)

        let criticalOnly = AlertThresholds(warningPercent: 80, criticalPercent: 90, warningEnabled: false)
        #expect(criticalOnly.level(for: 85) == .normal)
        #expect(criticalOnly.level(for: 95) == .critical)

        let off = AlertThresholds(
            warningPercent: 80, criticalPercent: 90, warningEnabled: false, criticalEnabled: false)
        #expect(off.level(for: 100) == .normal)
    }

    @Test("moving one level past the other pushes it along")
    func pushing() {
        var thresholds = thresholds
        thresholds.warningPercent = 95
        #expect(thresholds.criticalPercent == 96)
        thresholds.criticalPercent = 50
        #expect(thresholds.warningPercent == 49)
    }

    @Test("levels are clamped to their ranges")
    func clamping() {
        var thresholds = thresholds
        thresholds.warningPercent = 200
        #expect(thresholds.warningPercent == 99)
        #expect(thresholds.criticalPercent == 100)
        thresholds.criticalPercent = -5
        #expect(thresholds.criticalPercent == 2)
        #expect(thresholds.warningPercent == 1)
    }

    @Test("by default CPU never alerts, and disk starts higher than memory")
    func defaults() {
        #expect(AlertMetric.cpu.defaultThresholds.level(for: 100) == .normal)
        #expect(AlertMetric.memory.defaultThresholds.level(for: 81) == .warning)
        #expect(AlertMetric.disk.defaultThresholds.level(for: 81) == .normal)
    }

    @Test("notification text names the metric, level and displayed percentage")
    func notificationText() {
        #expect(Format.alertTitle(.disk, level: .critical) == "SSD critical")
        #expect(Format.alertTitle(.memory, level: .warning) == "Memory warning")
        #expect(Format.alertBody(.disk, percent: 80.6) == "SSD usage is at 81%.")
    }

    @Test("settings saved before notifications were optional keep their levels and still notify")
    func decodesOlderSettings() throws {
        let json = #"{"warning":70,"critical":80,"warningEnabled":true,"criticalEnabled":false}"#
        let decoded = try JSONDecoder().decode(AlertThresholds.self, from: Data(json.utf8))
        #expect(decoded == AlertThresholds(warningPercent: 70, criticalPercent: 80, criticalEnabled: false))
        #expect(decoded.notifies)
    }

    /// Uses its own defaults suite, never the app's settings.
    @Test("settings are saved, thresholds per metric")
    @MainActor func persistence() throws {
        let suite = "com.wyattjoh.stats.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = AlertSettings(defaults: defaults)
        #expect(!settings.showsStripes)
        settings[.memory].warningPercent = 70
        settings[.memory].notifies = false
        settings.showsStripes = true
        #expect(settings.delay == .none)
        settings.delay = .oneMinute

        let reloaded = AlertSettings(defaults: defaults)
        #expect(reloaded.showsStripes)
        #expect(reloaded.delay == .oneMinute)
        #expect(!reloaded[.memory].notifies)
        #expect(reloaded[.memory].warningPercent == 70)
        #expect(reloaded[.disk] == AlertMetric.disk.defaultThresholds)
    }
}
