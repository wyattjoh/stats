import Foundation

/// Reads boot volume capacity from URL resource values. Nothing walks the filesystem or runs
/// an external command.
enum DiskReader {
    /// Returns total and available-for-important-usage bytes, or nil if either is unavailable.
    static func read() -> DiskCapacity? {
        let root = URL(filePath: "/", directoryHint: .isDirectory)
        guard
            let values = try? root.resourceValues(forKeys: [
                .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
            ]),
            let total = values.volumeTotalCapacity,
            let available = values.volumeAvailableCapacityForImportantUsage
        else { return nil }
        return DiskCapacity(total: UInt64(max(total, 0)), available: UInt64(max(available, 0)))
    }
}
