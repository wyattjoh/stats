/// How long a metric has to stay at a level before it counts as an alert. Raw values are seconds,
/// and are saved, so existing ones must not change.
enum AlertDelay: Int, CaseIterable, Identifiable, Sendable {
    case none = 0
    case tenSeconds = 10
    case thirtySeconds = 30
    case oneMinute = 60
    case fiveMinutes = 300

    var id: Int { rawValue }
    var duration: Duration { .seconds(rawValue) }

    var name: String {
        switch self {
        case .none: "any length of time"
        case .tenSeconds: "10 seconds"
        case .thirtySeconds: "30 seconds"
        case .oneMinute: "1 minute"
        case .fiveMinutes: "5 minutes"
        }
    }
}

/// Turns one metric's momentary level into the level that has held for the delay. A rise waits for
/// the delay, and each level has its own clock; a fall applies immediately.
struct SustainedAlert: Equatable, Sendable {
    /// When the metric last rose to at least warning, and to critical; nil while below.
    private var warningSince: ContinuousClock.Instant?
    private var criticalSince: ContinuousClock.Instant?

    /// Records the momentary level. Returns the level to show and, while a higher one is still
    /// waiting, how long until it is due.
    mutating func update(
        _ level: AlertLevel, delay: Duration, now: ContinuousClock.Instant
    ) -> (level: AlertLevel, dueIn: Duration?) {
        warningSince = level >= .warning ? warningSince ?? now : nil
        criticalSince = level >= .critical ? criticalSince ?? now : nil

        let criticalWait = criticalSince.map { delay - (now - $0) }
        if let criticalWait, criticalWait <= .zero { return (.critical, nil) }
        let warningWait = warningSince.map { delay - (now - $0) }
        if let warningWait, warningWait <= .zero { return (.warning, criticalWait) }
        return (.normal, warningWait)
    }
}
