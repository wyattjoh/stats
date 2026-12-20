/// Raw cumulative CPU tick counts, summed across all cores. Plain counters from the reader.
struct CPUTicks: Equatable, Sendable {
    var user: UInt64
    var system: UInt64
    var nice: UInt64
    var idle: UInt64
}

/// System-wide CPU usage between two samples, as 0-100 percentages.
struct CPUUsage: Equatable, Sendable {
    /// User + nice share of total ticks.
    var userPercent: Double
    var systemPercent: Double

    /// (user + system + nice) over total ticks.
    var percent: Double { userPercent + systemPercent }

    /// Diffs two consecutive samples. Returns nil for the first sample (no previous),
    /// a zero or negative total delta, or any counter that went backwards.
    static func between(_ previous: CPUTicks?, _ current: CPUTicks) -> CPUUsage? {
        guard let previous else { return nil }
        guard
            current.user >= previous.user, current.system >= previous.system,
            current.nice >= previous.nice, current.idle >= previous.idle
        else { return nil }

        let user = Double(current.user - previous.user)
        let system = Double(current.system - previous.system)
        let nice = Double(current.nice - previous.nice)
        let idle = Double(current.idle - previous.idle)
        let total = user + system + nice + idle
        guard total > 0 else { return nil }

        return CPUUsage(
            userPercent: (user + nice) / total * 100,
            systemPercent: system / total * 100
        )
    }
}
