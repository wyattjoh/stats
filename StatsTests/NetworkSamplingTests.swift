import Testing

@testable import Stats

@Suite("Network sampling policy")
struct NetworkSamplingTests {
    private let start = ContinuousClock.now

    private func counters(_ interface: String = "en0", rx: UInt64, tx: UInt64) -> NetworkCounters {
        NetworkCounters(interface: interface, received: rx, sent: tx)
    }

    private func baseline(_ counters: NetworkCounters?) -> NetworkBaseline {
        NetworkBaseline(counters: counters, instant: start)
    }

    private func next(
        interface: String?, previous: NetworkBaseline?, afterSeconds seconds: Double = 5,
        read: (String) -> NetworkCounters?
    ) -> NetworkSampling.Update? {
        NetworkSampling.next(
            interface: interface, previous: previous, now: start.advanced(by: .seconds(seconds)),
            read: read)
    }

    @Test("the first sample shows the placeholder and starts a baseline")
    func firstSample() {
        let sample = counters(rx: 100, tx: 50)
        let update = NetworkSampling.next(
            interface: "en0", previous: nil, now: start, read: { _ in sample })
        #expect(
            update
                == .init(
                    reading: .measuring(interface: "en0"),
                    baseline: NetworkBaseline(counters: sample, instant: start)))
    }

    @Test("a later sample diffs against the baseline over measured time")
    func rate() {
        let update = next(
            interface: "en0", previous: baseline(counters(rx: 1_000, tx: 0)),
            read: { _ in counters(rx: 11_000, tx: 500) })
        #expect(
            update?.reading
                == .rate(NetworkRate(interface: "en0", receivedPerSecond: 2_000, sentPerSecond: 100)))
        #expect(update?.baseline.counters == counters(rx: 11_000, tx: 500))
        #expect(update?.baseline.instant == start.advanced(by: .seconds(5)))
    }

    @Test("a sample of the same interface under a second after the last is skipped without reading")
    func tooSoon() {
        var reads = 0
        let update = next(
            interface: "en0", previous: baseline(counters(rx: 1, tx: 1)), afterSeconds: 0.5,
            read: { _ in
                reads += 1
                return counters(rx: 2, tx: 2)
            })
        #expect(update == nil)
        #expect(reads == 0)
    }

    @Test("a sample exactly one second after the last is taken")
    func atMinimumGap() {
        let update = next(
            interface: "en0", previous: baseline(counters(rx: 0, tx: 0)), afterSeconds: 1,
            read: { _ in counters(rx: 100, tx: 100) })
        #expect(
            update?.reading
                == .rate(NetworkRate(interface: "en0", receivedPerSecond: 100, sentPerSecond: 100)))
    }

    @Test("an interface change inside the gap is not skipped and resets the baseline")
    func interfaceChangeInsideGap() {
        let update = next(
            interface: "utun4", previous: baseline(counters("en0", rx: 5, tx: 5)), afterSeconds: 0.1,
            read: { counters($0, rx: 900_000_000, tx: 800_000_000) })
        #expect(update?.reading == .measuring(interface: "utun4"))
        #expect(update?.baseline.counters == counters("utun4", rx: 900_000_000, tx: 800_000_000))
    }

    @Test("going offline is never skipped, even right after a sample, and drops the baseline")
    func offlineInsideGap() {
        let update = next(
            interface: nil, previous: baseline(counters(rx: 5, tx: 5)), afterSeconds: 0.1,
            read: { _ in Issue.record("must not read while offline"); return nil })
        #expect(update?.reading == .offline)
        #expect(update?.baseline == NetworkBaseline(counters: nil, instant: start.advanced(by: .seconds(0.1))))
    }

    @Test("an interface that cannot be read is measuring, not offline, and has no baseline")
    func unreadable() {
        let update = next(
            interface: "en0", previous: baseline(counters(rx: 5, tx: 5)), read: { _ in nil })
        #expect(update?.reading == .measuring(interface: "en0"))
        #expect(update?.baseline.counters == nil)
    }

    @Test("with no baseline counters a sample inside the gap is still taken")
    func noBaselineInsideGap() {
        let update = next(
            interface: "en0", previous: baseline(nil), afterSeconds: 0.1,
            read: { _ in counters(rx: 9, tx: 9) })
        #expect(update?.reading == .measuring(interface: "en0"))
        #expect(update?.baseline.counters == counters(rx: 9, tx: 9))
    }

    @Test("the first reading after coming back online is a placeholder, not a spike")
    func backOnline() {
        let update = next(
            interface: "en0", previous: baseline(nil), afterSeconds: 30,
            read: { _ in counters(rx: 9_999_999, tx: 9_999_999) })
        #expect(update?.reading == .measuring(interface: "en0"))
    }

    @Test("a counter going backwards shows the placeholder and restarts the baseline")
    func counterBackwards() {
        let update = next(
            interface: "en0", previous: baseline(counters(rx: 9_000, tx: 9_000)),
            read: { _ in counters(rx: 100, tx: 9_500) })
        #expect(update?.reading == .measuring(interface: "en0"))
        #expect(update?.baseline.counters == counters(rx: 100, tx: 9_500))
    }
}
