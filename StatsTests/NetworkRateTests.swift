import Testing

@testable import Stats

@Suite("Network rate from byte counters")
struct NetworkRateTests {
    private func counters(_ interface: String = "en0", rx: UInt64, tx: UInt64) -> NetworkCounters {
        NetworkCounters(interface: interface, received: rx, sent: tx)
    }

    @Test("normal case: byte deltas over elapsed seconds")
    func normalCase() {
        let reading = NetworkReading.between(
            counters(rx: 1_000, tx: 500), counters(rx: 11_000, tx: 2_500), elapsed: 5)
        #expect(
            reading
                == .rate(
                    NetworkRate(interface: "en0", receivedPerSecond: 2_000, sentPerSecond: 400)))
    }

    @Test("uneven elapsed time divides by the measured time, not the nominal interval")
    func unevenElapsed() {
        let previous = counters(rx: 0, tx: 0)
        let current = counters(rx: 10_000, tx: 5_000)
        #expect(
            NetworkReading.between(previous, current, elapsed: 2.5)
                == .rate(
                    NetworkRate(interface: "en0", receivedPerSecond: 4_000, sentPerSecond: 2_000)))
        #expect(
            NetworkReading.between(previous, current, elapsed: 20)
                == .rate(NetworkRate(interface: "en0", receivedPerSecond: 500, sentPerSecond: 250)))
    }

    @Test("an idle interface reports zero rates")
    func idle() {
        let sample = counters(rx: 123, tx: 456)
        #expect(
            NetworkReading.between(sample, sample, elapsed: 5)
                == .rate(NetworkRate(interface: "en0", receivedPerSecond: 0, sentPerSecond: 0)))
    }

    @Test("an interface name change resets the baseline instead of showing a spike")
    func interfaceChange() {
        let previous = counters("en0", rx: 5_000, tx: 5_000)
        let current = counters("utun4", rx: 900_000_000, tx: 800_000_000)
        #expect(
            NetworkReading.between(previous, current, elapsed: 5) == .measuring(interface: "utun4"))
    }

    @Test("a counter going backwards resets the baseline")
    func counterBackwards() {
        let previous = counters(rx: 9_000, tx: 9_000)
        #expect(
            NetworkReading.between(previous, counters(rx: 100, tx: 9_500), elapsed: 5)
                == .measuring(interface: "en0"))
        #expect(
            NetworkReading.between(previous, counters(rx: 9_500, tx: 100), elapsed: 5)
                == .measuring(interface: "en0"))
    }

    @Test("the first sample has nothing to diff against")
    func firstSample() {
        #expect(
            NetworkReading.between(nil, counters(rx: 1, tx: 1), elapsed: 0)
                == .measuring(interface: "en0"))
    }

    @Test("no elapsed time yields no value instead of dividing by zero")
    func zeroElapsed() {
        let sample = counters(rx: 1, tx: 1)
        #expect(NetworkReading.between(sample, sample, elapsed: 0) == .measuring(interface: "en0"))
        #expect(NetworkReading.between(sample, sample, elapsed: -1) == .measuring(interface: "en0"))
    }

    @Test("no current interface is offline, whatever came before")
    func offline() {
        #expect(NetworkReading.between(nil, nil, elapsed: 0) == .offline)
        #expect(NetworkReading.between(counters(rx: 1, tx: 1), nil, elapsed: 5) == .offline)
    }

    @Test("the first reading after coming back online is a placeholder, not a spike")
    func backOnline() {
        // `NetworkSampling` clears the baseline counters while offline, so the next sample has no previous counters.
        #expect(
            NetworkReading.between(nil, counters(rx: 9_999_999, tx: 9_999_999), elapsed: 30)
                == .measuring(interface: "en0"))
    }

    @Test("rates are only exposed for an active reading")
    func accessors() {
        let active = NetworkReading.rate(
            NetworkRate(interface: "en0", receivedPerSecond: 7, sentPerSecond: 3))
        #expect(active.rate?.receivedPerSecond == 7)
        #expect(active.rate?.sentPerSecond == 3)
        #expect(NetworkReading.offline.rate == nil)
        #expect(NetworkReading.measuring(interface: "en0").rate == nil)
    }
}

@Suite("Measured interface selection")
struct NetworkInterfaceTests {
    @Test("the first available interface of a satisfied path is measured")
    func firstAvailable() {
        #expect(
            NetworkInterface.toMeasure(isSatisfied: true, availableNames: ["utun4", "en0"])
                == "utun4")
        #expect(NetworkInterface.toMeasure(isSatisfied: true, availableNames: ["en0"]) == "en0")
    }

    @Test("an unsatisfied path is offline even if interfaces are listed")
    func unsatisfied() {
        #expect(NetworkInterface.toMeasure(isSatisfied: false, availableNames: ["en0"]) == nil)
    }

    @Test("a satisfied path with no interfaces is offline")
    func noInterfaces() {
        #expect(NetworkInterface.toMeasure(isSatisfied: true, availableNames: []) == nil)
    }
}
