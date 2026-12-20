import Foundation

/// Reads boot volume capacity from URL resource values. No arithmetic beyond unpacking;
/// nothing walks the filesystem or runs an external command.
enum DiskReader {
    /// Returns (total, available for important usage) in bytes, or nil if either is unavailable.
    static func read() -> (total: UInt64, available: UInt64)? {
        let root = URL(filePath: "/", directoryHint: .isDirectory)
        guard
            let values = try? root.resourceValues(forKeys: [
                .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
            ]),
            let total = values.volumeTotalCapacity,
            let available = values.volumeAvailableCapacityForImportantUsage
        else { return nil }
        return (UInt64(max(total, 0)), UInt64(max(available, 0)))
    }
}
