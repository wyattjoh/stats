import Testing

@testable import Stats

@Suite("Memory usage from VM page counts")
struct MemoryUsageTests {
    private let pageSize: UInt64 = 16384
    private let gigabyte: UInt64 = 1 << 30

    @Test("used is (internal - purgeable + wired + compressor) pages times page size")
    func formula() {
        let snapshot = MemorySnapshot(
            internalPages: 500_000, purgeablePages: 100_000, wiredPages: 200_000,
            compressorPages: 50_000, pageSize: pageSize, physicalBytes: 16 * gigabyte)
        let usage = MemoryUsage(snapshot)
        // (500_000 - 100_000 + 200_000 + 50_000) pages = 650_000 pages
        #expect(usage.usedBytes == 650_000 * pageSize)
        #expect(usage.totalBytes == 16 * gigabyte)
    }

    @Test("percent is used bytes over physical RAM")
    func percent() {
        let snapshot = MemorySnapshot(
            internalPages: 262_144, purgeablePages: 0, wiredPages: 0,
            compressorPages: 0, pageSize: pageSize, physicalBytes: 8 * gigabyte)
        // 262_144 pages * 16 KiB = 4 GiB of 8 GiB
        #expect(MemoryUsage(snapshot).percent == 50)
    }

    @Test("more purgeable than internal pages does not underflow")
    func purgeableExceedsInternal() {
        let snapshot = MemorySnapshot(
            internalPages: 1_000, purgeablePages: 5_000, wiredPages: 2_000,
            compressorPages: 500, pageSize: pageSize, physicalBytes: gigabyte)
        // internal - purgeable clamps to 0, so used = (2_000 + 500) pages
        #expect(MemoryUsage(snapshot).usedBytes == 2_500 * pageSize)
    }

    @Test("percent is clamped to 100 when counters exceed physical RAM")
    func clampsToTotal() {
        let snapshot = MemorySnapshot(
            internalPages: 10_000_000, purgeablePages: 0, wiredPages: 0,
            compressorPages: 0, pageSize: pageSize, physicalBytes: gigabyte)
        let usage = MemoryUsage(snapshot)
        #expect(usage.percent == 100)
    }

    @Test("zero physical RAM yields 0% instead of dividing by zero")
    func zeroPhysical() {
        let snapshot = MemorySnapshot(
            internalPages: 10, purgeablePages: 0, wiredPages: 0,
            compressorPages: 0, pageSize: pageSize, physicalBytes: 0)
        #expect(MemoryUsage(snapshot).percent == 0)
    }
}
