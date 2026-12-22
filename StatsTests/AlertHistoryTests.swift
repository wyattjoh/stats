import Testing

@testable import Stats

@Suite("When alerts are announced")
struct AlertHistoryTests {
    private let start = ContinuousClock.now

    /// Feeds (seconds, level) samples and returns the seconds at which an alert was announced.
    private func announcements(_ samples: [(Int, AlertLevel)]) -> [Int] {
        var history = AlertHistory()
        return samples.filter { history.shouldAnnounce($0.1, now: start + .seconds($0.0)) }.map(\.0)
    }

    @Test("each rise to a new level is announced once")
    func rising() {
        #expect(
            announcements([(0, .normal), (5, .warning), (10, .warning), (15, .critical), (20, .critical)])
                == [5, 15])
    }

    @Test("a level already reached at launch is announced")
    func atLaunch() {
        #expect(announcements([(0, .critical)]) == [0])
    }

    @Test("falling is never announced")
    func falling() {
        #expect(announcements([(0, .critical), (5, .warning), (10, .normal)]) == [0])
    }

    @Test("hovering around a threshold is announced once")
    func hovering() {
        #expect(announcements([(0, .warning), (5, .normal), (200, .warning), (205, .normal), (400, .warning)]) == [0])
    }

    @Test("an alert is announced again after the lower level held for the re-arm delay")
    func rearming() {
        #expect(announcements([(0, .warning), (5, .normal), (304, .warning)]) == [0])
        #expect(announcements([(0, .warning), (5, .normal), (305, .warning)]) == [0, 305])
        #expect(announcements([(0, .critical), (5, .warning), (305, .critical)]) == [0, 305])
    }
}
