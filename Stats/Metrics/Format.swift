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

    private static func wholeNumber(_ percent: Double) -> Int {
        Int(min(max(percent, 0), 100).rounded())
    }
}
