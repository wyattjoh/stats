import Foundation

/// Pure display formatting shared by every metric. No system calls, no state.
enum Format {
    /// Digit-width stand-ins so fields keep a fixed width under monospaced digits.
    static let figureSpace = "\u{2007}"
    static let dash = "\u{2012}"  // FIGURE DASH

    /// Detail row value while a metric has no reading.
    static let detailPlaceholder = dash + dash

    /// Fixed-width inline percentage: whole number padded to three characters plus "%".
    /// A nil value renders dashes at the same width.
    static func percentField(_ percent: Double?) -> String {
        guard let percent else { return String(repeating: dash, count: 3) + "%" }
        return pad(String(wholeNumber(percent)), to: 3) + "%"
    }

    /// Left-pads `text` with figure spaces to `count` characters.
    static func pad(_ text: String, to count: Int) -> String {
        String(repeating: figureSpace, count: max(0, count - text.count)) + text
    }

    /// CPU detail row: total with the user and system split, or dashes before two samples exist.
    static func cpuDetail(_ usage: CPUUsage?) -> String {
        guard let usage else { return "CPU: \(detailPlaceholder)" }
        // Round the total and the user share, and derive system from them, so the split always adds up.
        let total = wholeNumber(usage.percent)
        let user = min(wholeNumber(usage.userPercent), total)
        return "CPU: \(total)% (user \(user)%, system \(total - user)%)"
    }

    /// Memory detail row: used GB of total GB, or dashes before the first reading.
    static func memoryDetail(_ usage: MemoryUsage?) -> String {
        guard let usage else { return "Memory: \(detailPlaceholder)" }
        return "Memory: \(gigabytes(usage.usedBytes, decimals: 1)) GB of \(gigabytes(usage.totalBytes, decimals: 0)) GB"
    }

    /// Binary gigabytes (1024^3, as Activity Monitor shows them) with a fixed number of decimals.
    private static func gigabytes(_ bytes: UInt64, decimals: Int) -> String {
        String(format: "%.\(decimals)f", Double(bytes) / Double(1 << 30))
    }

    /// Disk detail row: free of total in decimal units (powers of 1000, as Finder reports), or dashes.
    static func diskDetail(_ usage: DiskUsage?) -> String {
        guard let usage else { return "Disk: \(detailPlaceholder)" }
        return "Disk: \(decimalSize(usage.freeBytes)) free of \(decimalSize(usage.totalBytes))"
    }

    private static func decimalSize(_ bytes: UInt64) -> String {
        String(format: "%.2f GB", Double(bytes) / 1_000_000_000)
    }

    private static func wholeNumber(_ percent: Double) -> Int {
        Int(min(max(percent, 0), 100).rounded())
    }
}
