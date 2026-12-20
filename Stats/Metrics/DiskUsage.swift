/// Raw boot volume capacity in bytes. Plain values from the reader.
struct DiskCapacity: Equatable, Sendable {
    var total: UInt64
    /// Available for important usage: free plus purgeable.
    var available: UInt64
}

/// Boot volume usage from raw capacity counters, matching Finder: purgeable space counts as free.
struct DiskUsage: Equatable, Sendable {
    var totalBytes: UInt64
    /// Capacity available for important usage (free plus purgeable), never above `totalBytes`.
    var freeBytes: UInt64

    /// nil when the total is zero, so there is never a division by zero.
    init?(totalBytes: UInt64, availableBytes: UInt64) {
        guard totalBytes > 0 else { return nil }
        self.totalBytes = totalBytes
        self.freeBytes = min(availableBytes, totalBytes)
    }

    /// (total - available for important usage) over total, as 0-100.
    var percent: Double {
        Double(totalBytes - freeBytes) / Double(totalBytes) * 100
    }
}
