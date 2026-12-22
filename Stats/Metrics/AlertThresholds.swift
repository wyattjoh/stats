/// How urgently a metric needs attention, from its current value and its thresholds.
/// Ordered from least to most urgent.
enum AlertLevel: Comparable, Sendable {
    case normal
    case warning
    case critical

    /// The word shown for an alert; nil while normal.
    var word: String? {
        switch self {
        case .normal: nil
        case .warning: "warning"
        case .critical: "critical"
        }
    }
}

/// The percentage metrics that can raise alerts, in label order. Raw values are part of the
/// saved settings keys, so they must not change.
enum AlertMetric: String, CaseIterable, Identifiable, Sendable {
    case cpu
    case memory
    case disk

    var id: String { rawValue }

    var name: String {
        switch self {
        case .cpu: "CPU"
        case .memory: "Memory"
        case .disk: "SSD"
        }
    }

    /// CPU starts off because short bursts of full load are normal; disk starts higher than memory
    /// because it moves slowly and often sits above 80%.
    var defaultThresholds: AlertThresholds {
        switch self {
        case .cpu:
            AlertThresholds(warningPercent: 80, criticalPercent: 90, warningEnabled: false, criticalEnabled: false)
        case .memory: AlertThresholds(warningPercent: 80, criticalPercent: 90)
        case .disk: AlertThresholds(warningPercent: 90, criticalPercent: 95)
        }
    }
}

/// The warning and critical levels of one metric. Each can be switched off on its own.
/// Warning always stays below critical: moving one past the other pushes the other along.
struct AlertThresholds: Codable, Equatable, Sendable {
    static let warningRange = 1...99
    static let criticalRange = 2...100

    var warningEnabled: Bool
    var criticalEnabled: Bool
    /// Whether reaching an enabled level also posts a notification.
    var notifies: Bool
    private var warning: Int
    private var critical: Int

    init(
        warningPercent: Int, criticalPercent: Int, warningEnabled: Bool = true, criticalEnabled: Bool = true,
        notifies: Bool = true
    ) {
        self.warningEnabled = warningEnabled
        self.criticalEnabled = criticalEnabled
        self.notifies = notifies
        warning = Self.clamp(warningPercent, to: Self.warningRange)
        critical = max(Self.clamp(criticalPercent, to: Self.criticalRange), warning + 1)
    }

    /// Settings saved before `notifies` existed decode with notifications on, as they behaved then.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            warningPercent: try values.decode(Int.self, forKey: .warning),
            criticalPercent: try values.decode(Int.self, forKey: .critical),
            warningEnabled: try values.decode(Bool.self, forKey: .warningEnabled),
            criticalEnabled: try values.decode(Bool.self, forKey: .criticalEnabled),
            notifies: try values.decodeIfPresent(Bool.self, forKey: .notifies) ?? true)
    }

    var isEnabled: Bool { warningEnabled || criticalEnabled }

    var warningPercent: Int {
        get { warning }
        set {
            warning = Self.clamp(newValue, to: Self.warningRange)
            critical = max(critical, warning + 1)
        }
    }

    var criticalPercent: Int {
        get { critical }
        set {
            critical = Self.clamp(newValue, to: Self.criticalRange)
            warning = min(warning, critical - 1)
        }
    }

    /// Compares the rounded percentage, so a value displayed as "80%" always reaches a threshold of 80.
    func level(for percent: Double?) -> AlertLevel {
        guard let percent else { return .normal }
        let shown = Format.wholeNumber(percent)
        if criticalEnabled, shown >= critical { return .critical }
        if warningEnabled, shown >= warning { return .warning }
        return .normal
    }

    private static func clamp(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
