/// Raw VM page counts, the host page size and physical RAM. Plain values from the reader.
struct MemorySnapshot: Equatable, Sendable {
    var internalPages: UInt64
    var purgeablePages: UInt64
    var wiredPages: UInt64
    var compressorPages: UInt64
    var pageSize: UInt64
    var physicalBytes: UInt64
}

/// Memory in use, matching Activity Monitor's "Memory Used".
struct MemoryUsage: Equatable, Sendable {
    var usedBytes: UInt64
    var totalBytes: UInt64

    /// Used over physical RAM as a 0-100 percentage; 0 when the total is unknown.
    var percent: Double {
        guard totalBytes > 0 else { return 0 }
        return min(Double(usedBytes) / Double(totalBytes) * 100, 100)
    }

    /// Used = (internal - purgeable + wired + compressor) pages times page size.
    init(_ snapshot: MemorySnapshot) {
        let appPages = snapshot.internalPages.subtractingReportingOverflow(snapshot.purgeablePages)
        let pages = (appPages.overflow ? 0 : appPages.partialValue)
            + snapshot.wiredPages + snapshot.compressorPages
        self.init(usedBytes: pages * snapshot.pageSize, totalBytes: snapshot.physicalBytes)
    }

    init(usedBytes: UInt64, totalBytes: UInt64) {
        self.usedBytes = usedBytes
        self.totalBytes = totalBytes
    }
}
