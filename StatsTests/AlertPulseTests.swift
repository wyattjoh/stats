import Testing

@testable import Stats

@Suite("Critical alert pulse")
struct AlertPulseTests {
    @Test(
        "fades from deep to light and back once per period",
        arguments: [(0.0, 0.0), (0.25, 0.5), (0.5, 1.0), (0.75, 0.5), (1.0, 0.0), (1.5, 1.0)])
    func lightness(periods: Double, expected: Double) {
        #expect(abs(AlertPulse.lightness(at: periods * AlertPulse.period) - expected) < 0.000_001)
    }
}
