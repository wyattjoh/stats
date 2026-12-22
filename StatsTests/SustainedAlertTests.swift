import Testing

@testable import Stats

@Suite("Alerts that have to hold for a delay")
struct SustainedAlertTests {
    private let start = ContinuousClock.now

    /// Feeds (seconds, momentary level) samples and returns the level shown after each.
    private func shown(_ samples: [(Int, AlertLevel)], delay: AlertDelay = .thirtySeconds) -> [AlertLevel] {
        var alert = SustainedAlert()
        return samples.map { alert.update($0.1, delay: delay.duration, now: start + .seconds($0.0)).level }
    }

    @Test("without a delay every level shows at once")
    func noDelay() {
        #expect(shown([(0, .warning), (5, .critical), (10, .normal)], delay: .none) == [.warning, .critical, .normal])
    }

    @Test("a level shows once it has held for the delay")
    func holds() {
        #expect(shown([(0, .critical), (29, .critical), (30, .critical)]) == [.normal, .normal, .critical])
    }

    @Test("a short spike never shows, and the next one starts over")
    func spike() {
        #expect(
            shown([(0, .critical), (20, .normal), (25, .critical), (40, .critical), (55, .critical)])
                == [.normal, .normal, .normal, .normal, .critical])
    }

    @Test("warning shows while critical is still waiting")
    func separateClocks() {
        #expect(
            shown([(0, .warning), (20, .critical), (30, .critical), (50, .critical)])
                == [.normal, .normal, .warning, .critical])
    }

    @Test("falling applies immediately")
    func falling() {
        #expect(shown([(0, .critical), (30, .critical), (35, .warning), (40, .normal)]) == [.normal, .critical, .warning, .normal])
    }

    @Test("reports when the waiting level is due")
    func dueIn() {
        var alert = SustainedAlert()
        #expect(alert.update(.warning, delay: .seconds(30), now: start).dueIn == .seconds(30))
        #expect(alert.update(.critical, delay: .seconds(30), now: start + .seconds(10)).dueIn == .seconds(20))
        #expect(alert.update(.critical, delay: .seconds(30), now: start + .seconds(30)).dueIn == .seconds(10))
        #expect(alert.update(.critical, delay: .seconds(30), now: start + .seconds(40)).dueIn == nil)
        #expect(alert.update(.normal, delay: .seconds(30), now: start + .seconds(41)).dueIn == nil)
    }
}
