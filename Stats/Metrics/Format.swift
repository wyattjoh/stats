import Foundation

/// Pure display formatting shared by every metric. No system calls, no state.
enum Format {
    /// Digit-width placeholder character (FIGURE DASH), so dashes line up under monospaced digits.
    static let dash = "\u{2012}"

    /// Detail row value while a metric has no reading.
    static let detailPlaceholder = dash + dash

    /// The widest inline percentage. The label sizes each percentage slot with it, so the item
    /// width never changes as values tick.
    static let percentTemplate = "100%"

    /// Inline percentage: a whole number plus "%", or dashes while there is no reading.
    static func percent(_ percent: Double?) -> String {
        guard let percent else { return detailPlaceholder + "%" }
        return "\(wholeNumber(percent))%"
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

    /// Notification title, e.g. "SSD critical".
    static func alertTitle(_ metric: AlertMetric, level: AlertLevel) -> String {
        switch level {
        case .normal: "\(metric.name) normal"
        case .warning: "\(metric.name) warning"
        case .critical: "\(metric.name) critical"
        }
    }

    /// Notification body, e.g. "SSD usage is at 81%."
    static func alertBody(_ metric: AlertMetric, percent: Double?) -> String {
        "\(metric.name) usage is at \(Self.percent(percent))."
    }

    /// A percentage as displayed: clamped to 0-100 and rounded.
    static func wholeNumber(_ percent: Double) -> Int {
        Int(min(max(percent, 0), 100).rounded())
    }
}
