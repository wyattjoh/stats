import Testing

@testable import Stats

@Suite("Disk usage from capacity")
struct DiskUsageTests {
    @Test("used percent is (total - available for important usage) over total")
    func normalCase() throws {
        let usage = try #require(DiskUsage(totalBytes: 500_000_000_000, availableBytes: 125_000_000_000))
        #expect(usage.percent == 75)
        #expect(usage.freeBytes == 125_000_000_000)
        #expect(usage.totalBytes == 500_000_000_000)
    }

    @Test("a full disk is 100% and an empty disk is 0%")
    func extremes() throws {
        #expect(try #require(DiskUsage(totalBytes: 1000, availableBytes: 0)).percent == 100)
        #expect(try #require(DiskUsage(totalBytes: 1000, availableBytes: 1000)).percent == 0)
    }

    @Test("a zero total yields no value instead of dividing by zero")
    func zeroTotal() {
        #expect(DiskUsage(totalBytes: 0, availableBytes: 0) == nil)
        #expect(DiskUsage(totalBytes: 0, availableBytes: 10) == nil)
    }

    @Test("available above total is clamped so the percent stays in range")
    func availableAboveTotal() throws {
        let usage = try #require(DiskUsage(totalBytes: 1000, availableBytes: 1500))
        #expect(usage.percent == 0)
        #expect(usage.freeBytes == 1000)
    }
}
