/// Decides when one metric's alert deserves a notification: when its level rises above the last one
/// announced. A value hovering around a threshold is announced once, because the lower level has to
/// hold for `rearmDelay` before the same alert can be announced again.
struct AlertHistory: Equatable, Sendable {
    static let rearmDelay: Duration = .seconds(300)

    private var current = AlertLevel.normal
    private var announced = AlertLevel.normal
    /// When the level first fell below `announced`; nil while it hasn't.
    private var lowerSince: ContinuousClock.Instant?

    /// Records the latest level and returns whether to announce it.
    mutating func shouldAnnounce(_ level: AlertLevel, now: ContinuousClock.Instant) -> Bool {
        if let since = lowerSince, now - since >= Self.rearmDelay {
            announced = current
            lowerSince = nil
        }
        current = level
        if level > announced {
            announced = level
            lowerSince = nil
            return true
        }
        lowerSince = level < announced ? lowerSince ?? now : nil
        return false
    }
}
