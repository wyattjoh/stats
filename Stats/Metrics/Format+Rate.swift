import Foundation

/// Network rate formatting. Rates are bytes per second, scaled in powers of 1024.
extension Format {
    /// Inline rate field, split so the view can draw the unit in a monospaced face.
    ///
    /// `number` is always 4 characters and `unit` 1, so every value has the same width:
    /// - K is a whole number, M and G use one decimal below 100 and a whole number above.
    /// - A value is shown in the next unit as soon as it would round to 1000 or more, so a number
    ///   never needs a fourth digit (1023 K shows as 1.0 M).
    /// - A whole number is three digits plus U+2008 PUNCTUATION SPACE, which is as wide as the
    ///   decimal point in "12.3", so whole and decimal forms render at the same width.
    /// A nil value renders dashes at the same width.
    static func rateParts(_ bytesPerSecond: Double?) -> (number: String, unit: String) {
        guard let bytesPerSecond else {
            return (String(repeating: dash, count: 3) + punctuation, dash)
        }

        var value = max(bytesPerSecond, 0) / 1024
        var unit = 0
        while unit < 2, value.rounded() >= 1000 {
            value /= 1024
            unit += 1
        }
        value = min(value, 999)

        let tenths = (value * 10).rounded() / 10
        if unit > 0, tenths < 100 {
            let digits = String(format: "%.1f", tenths)
            return (pad(digits, to: 4), rateUnits[unit])
        }
        return (pad(String(Int(value.rounded())), to: 3) + punctuation, rateUnits[unit])
    }

    /// Fixed-width inline rate: the number followed by its unit letter.
    static func rateField(_ bytesPerSecond: Double?) -> String {
        let parts = rateParts(bytesPerSecond)
        return parts.number + parts.unit
    }

    /// Full-unit rate for a menu detail row, e.g. "1.5 MB/s". Unpadded.
    static func rateDetail(_ bytesPerSecond: Double) -> String {
        var value = max(bytesPerSecond, 0)
        var unit = 0
        while unit < detailUnits.count - 1, roundedDetail(value, unit: unit) >= 1024 {
            value /= 1024
            unit += 1
        }
        let rounded = roundedDetail(value, unit: unit)
        let number = unit == 0 ? String(Int(rounded)) : String(format: "%.1f", rounded)
        return "\(number) \(detailUnits[unit])/s"
    }

    /// Network detail row: interface with both rates, dashes while measuring, or "Offline".
    static func networkDetail(_ reading: NetworkReading) -> String {
        switch reading {
        case .offline:
            return "Network: Offline"
        case .measuring(let interface):
            guard let interface else { return "Network: \(dash)\(dash)" }
            return "Network: \(interface) \u{2193} \(dash)\(dash) \u{2191} \(dash)\(dash)"
        case .rate(let rate):
            let down = rateDetail(rate.receivedPerSecond)
            let up = rateDetail(rate.sentPerSecond)
            return "Network: \(rate.interface) \u{2193} \(down) \u{2191} \(up)"
        }
    }

    private static let punctuation = "\u{2008}"  // PUNCTUATION SPACE: as wide as a decimal point
    private static let rateUnits = ["K", "M", "G"]
    private static let detailUnits = ["B", "KB", "MB", "GB"]

    private static func pad(_ text: String, to count: Int) -> String {
        String(repeating: padding, count: max(0, count - text.count)) + text
    }

    private static func roundedDetail(_ value: Double, unit: Int) -> Double {
        unit == 0 ? value.rounded() : (value * 10).rounded() / 10
    }
}
