import Foundation
import Observation

/// The user's alert thresholds and appearance, saved to user defaults as they change. Each metric has its own key,
/// so adding a metric never resets the others.
@Observable
@MainActor
final class AlertSettings {
    /// Hazard stripes on the left edge of an alert card.
    var showsStripes: Bool {
        didSet { defaults.set(showsStripes, forKey: Self.stripesKey) }
    }

    private var thresholds: [AlertMetric: AlertThresholds]
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        showsStripes = defaults.bool(forKey: Self.stripesKey)
        thresholds = AlertMetric.allCases.reduce(into: [:]) { result, metric in
            guard let data = defaults.data(forKey: Self.key(metric)) else { return }
            result[metric] = try? JSONDecoder().decode(AlertThresholds.self, from: data)
        }
    }

    subscript(metric: AlertMetric) -> AlertThresholds {
        get { thresholds[metric] ?? metric.defaultThresholds }
        set {
            thresholds[metric] = newValue
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            defaults.set(data, forKey: Self.key(metric))
        }
    }

    private static let stripesKey = "appearance.hazardStripes"

    private static func key(_ metric: AlertMetric) -> String { "alerts.\(metric.rawValue)" }
}
