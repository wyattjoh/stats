/// The previous network sample: its counters (nil while offline or unreadable) and when it was taken.
struct NetworkBaseline: Equatable, Sendable {
    var counters: NetworkCounters?
    var instant: ContinuousClock.Instant
}

/// The policy for when a network sample is taken and what it shows. Keeps the store free of decisions.
enum NetworkSampling {
    /// Samples of the same interface closer together than this are skipped.
    static let minimumGap: Duration = .seconds(1)

    struct Update: Equatable, Sendable {
        var reading: NetworkReading
        var baseline: NetworkBaseline
    }

    /// The reading and baseline to publish for a sample of `interface` (nil = offline) taken at `now`,
    /// or nil to skip it and keep the previous baseline.
    ///
    /// - A sample of the same interface closer than `minimumGap` to the last is skipped without
    ///   reading, so a path-change sample next to a timer tick never divides by a few milliseconds.
    ///   Going offline and changing interface are never skipped.
    /// - An interface whose counters cannot be read right now is still a connection: it shows
    ///   `.measuring`, not `.offline`, and drops the baseline.
    /// - Otherwise the reading is `NetworkReading.between` the previous counters and these.
    static func next(
        interface: String?, previous: NetworkBaseline?, now: ContinuousClock.Instant,
        read: (String) -> NetworkCounters?
    ) -> Update? {
        if let interface, let previous, interface == previous.counters?.interface,
            now - previous.instant < minimumGap
        {
            return nil
        }

        let counters = interface.flatMap(read)
        let baseline = NetworkBaseline(counters: counters, instant: now)
        if let interface, counters == nil {
            return Update(reading: .measuring(interface: interface), baseline: baseline)
        }
        let elapsed = previous.map { (now - $0.instant) / .seconds(1) } ?? 0
        return Update(
            reading: .between(previous?.counters, counters, elapsed: elapsed), baseline: baseline)
    }
}
