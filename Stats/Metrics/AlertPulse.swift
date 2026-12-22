import Foundation

/// The siren pulse of a critical alert: a smooth fade from deep red to light red and back.
enum AlertPulse {
    /// Seconds per full pulse; well under the three flashes per second that can trigger seizures.
    static let period: TimeInterval = 1.5

    /// How light the red is after `elapsed` seconds: 0 is deep red, 1 is light red. Follows a cosine,
    /// so it eases at both ends instead of jumping.
    static func lightness(at elapsed: TimeInterval) -> Double {
        (1 - cos(elapsed / period * 2 * .pi)) / 2
    }
}
