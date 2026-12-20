import Testing

@testable import Stats

@Suite("CPU usage from tick counts")
struct CPUUsageTests {
    @Test("normal case: busy ticks over total ticks between two samples")
    func normalCase() throws {
        let previous = CPUTicks(user: 100, system: 50, nice: 10, idle: 840)
        let current = CPUTicks(user: 160, system: 80, nice: 20, idle: 940)
        // deltas: user 60, system 30, nice 10, idle 100 => busy 100 of total 200
        let usage = try #require(CPUUsage.between(previous, current))
        #expect(usage.percent == 50)
        #expect(usage.userPercent == 35)  // user + nice
        #expect(usage.systemPercent == 15)
    }

    @Test("fully idle machine reports 0%")
    func fullyIdle() throws {
        let previous = CPUTicks(user: 10, system: 10, nice: 0, idle: 100)
        let current = CPUTicks(user: 10, system: 10, nice: 0, idle: 600)
        let usage = try #require(CPUUsage.between(previous, current))
        #expect(usage.percent == 0)
        #expect(usage.userPercent == 0)
        #expect(usage.systemPercent == 0)
    }

    @Test("fully busy machine reports 100%")
    func fullyBusy() throws {
        let previous = CPUTicks(user: 0, system: 0, nice: 0, idle: 0)
        let current = CPUTicks(user: 300, system: 100, nice: 0, idle: 0)
        let usage = try #require(CPUUsage.between(previous, current))
        #expect(usage.percent == 100)
    }

    @Test("zero total delta yields no value instead of dividing by zero")
    func zeroTotalDelta() {
        let sample = CPUTicks(user: 10, system: 20, nice: 5, idle: 65)
        #expect(CPUUsage.between(sample, sample) == nil)
    }

    @Test("a counter going backwards yields no value")
    func counterBackwards() {
        let previous = CPUTicks(user: 100, system: 20, nice: 5, idle: 65)
        let current = CPUTicks(user: 50, system: 20, nice: 5, idle: 200)
        #expect(CPUUsage.between(previous, current) == nil)
    }

    @Test("the first sample has nothing to diff against")
    func firstSample() {
        let current = CPUTicks(user: 10, system: 20, nice: 5, idle: 65)
        #expect(CPUUsage.between(nil, current) == nil)
    }
}
