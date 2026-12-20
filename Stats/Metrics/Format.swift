import Foundation

/// Pure display formatting shared by every metric. No system calls, no state.
enum Format {
    /// Digit-width stand-ins so fields keep a fixed width under monospaced digits.
    static let padding = "\u{2007}"  // FIGURE SPACE
    static let dash = "\u{2012}"  // FIGURE DASH

    /// Fixed-width inline percentage: whole number padded to three characters plus "%".
    /// A nil value renders dashes at the same width.
    static func percentField(_ percent: Double?) -> String {
        guard let percent else { return String(repeating: dash, count: 3) + "%" }
        let digits = String(wholeNumber(percent))
        let pad = String(repeating: padding, count: max(0, 3 - digits.count))
        return pad + digits + "%"
    }

    /// Unpadded whole-number percentage for menu detail rows.
    static func wholePercent(_ percent: Double) -> String {
        "\(wholeNumber(percent))%"
    }

    /// CPU detail row: total with the user and system split, or dashes before two samples exist.
    static func cpuDetail(_ usage: CPUUsage?) -> String {
        guard let usage else { return "CPU: \(dash)\(dash)" }
        // Round the total and the user share, and derive system from them, so the split always adds up.
        let total = wholeNumber(usage.percent)
        let user = min(wholeNumber(usage.userPercent), total)
        return "CPU: \(total)% (user \(user)%, system \(total - user)%)"
    }

    /// Memory detail row: used GB of total GB, or dashes before the first reading.
    static func memoryDetail(_ usage: MemoryUsage?) -> String {
        guard let usage else { return "Memory: \(dash)\(dash)" }
        return "Memory: \(gigabytes(usage.usedBytes, decimals: 1)) GB of \(gigabytes(usage.totalBytes, decimals: 0)) GB"
    }

    /// Binary gigabytes (1024^3, as Activity Monitor shows them) with a fixed number of decimals.
    private static func gigabytes(_ bytes: UInt64, decimals: Int) -> String {
        String(format: "%.\(decimals)f", Double(bytes) / Double(1 << 30))
    }

    /// Disk detail row: free of total in decimal units (powers of 1000, as Finder reports), or dashes.
    static func diskDetail(_ usage: DiskUsage?) -> String {
        guard let usage else { return "Disk: \(dash)\(dash)" }
        return "Disk: \(decimalSize(usage.freeBytes)) free of \(decimalSize(usage.totalBytes))"
    }

    private static func decimalSize(_ bytes: UInt64) -> String {
        let gigabytes = Double(bytes) / 1_000_000_000
        if gigabytes >= 1000 { return String(format: "%.1f TB", gigabytes / 1000) }
        return String(format: "%.1f GB", gigabytes)
    }

    private static func wholeNumber(_ percent: Double) -> Int {
        Int(min(max(percent, 0), 100).rounded())
    }
}
