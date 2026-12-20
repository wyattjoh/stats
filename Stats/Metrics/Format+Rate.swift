import Foundation

/// Network rate formatting. Rates are bytes per second, scaled in powers of 1024.
extension Format {
    /// The widest inline rate. The label sizes each rate slot with it, so the item width never
    /// changes as values tick.
    static let rateTemplate = "999M"

    /// Inline rate with a one-letter unit, at most four characters: K is a whole number, M and G
    /// show one decimal below 10 ("2.1M") and a whole number above ("12M"). A value moves to the
    /// next unit as soon as it would round to 1000, so it never needs a fourth digit. Rates under
    /// 1 K show as "0K". A nil value renders dashes.
    static func rate(_ bytesPerSecond: Double?) -> String {
        guard let bytesPerSecond else { return detailPlaceholder }

        var value = max(bytesPerSecond, 0) / 1024
        var unit = 0
        while unit < rateUnits.count - 1, value.rounded() >= 1000 {
            value /= 1024
            unit += 1
        }
        value = min(value, 999)

        let roundedValue = tenths(value)
        if unit > 0, roundedValue < 10 {
            return String(format: "%.1f", roundedValue) + rateUnits[unit]
        }
        return String(Int(value.rounded())) + rateUnits[unit]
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
            guard let interface else { return "Network: \(detailPlaceholder)" }
            return "Network: \(interface) \u{2193} \(detailPlaceholder) \u{2191} \(detailPlaceholder)"
        case .rate(let rate):
            let down = rateDetail(rate.receivedPerSecond)
            let up = rateDetail(rate.sentPerSecond)
            return "Network: \(rate.interface) \u{2193} \(down) \u{2191} \(up)"
        }
    }

    private static let rateUnits = ["K", "M", "G"]
    private static let detailUnits = ["B", "KB", "MB", "GB"]

    private static func tenths(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    private static func roundedDetail(_ value: Double, unit: Int) -> Double {
        unit == 0 ? value.rounded() : tenths(value)
    }
}
