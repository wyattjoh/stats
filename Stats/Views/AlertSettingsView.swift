import AppKit
import SwiftUI

/// The settings window: a warning and a critical level for each percentage metric, then appearance.
struct AlertSettingsView: View {
    static let windowID = "settings"

    let store: MetricsStore
    @Bindable var settings: AlertSettings

    var body: some View {
        Form {
            ForEach(AlertMetric.allCases) { metric in
                Section {
                    ThresholdRows(
                        thresholds: Binding(get: { settings[metric] }, set: { settings[metric] = $0 }))
                } header: {
                    HStack {
                        Text(metric.name)
                        Spacer()
                        Text("Now \(Format.percent(store.percent(of: metric)))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("Appearance") {
                Toggle("Hazard stripes on alerts", isOn: $settings.showsStripes)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .fixedSize()
    }
}

/// Opens the settings window in front; a menubar-only app is never active on its own.
struct SettingsButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Settings\u{2026}") {
            openWindow(id: AlertSettingsView.windowID)
            NSApplication.shared.activate()
        }
        .keyboardShortcut(",")
    }
}

private struct ThresholdRows: View {
    @Binding var thresholds: AlertThresholds

    var body: some View {
        ThresholdRow(
            title: "Warning", color: AlertColor.warning, range: AlertThresholds.warningRange,
            isEnabled: $thresholds.warningEnabled, percent: $thresholds.warningPercent)
        ThresholdRow(
            title: "Critical", color: AlertColor.critical, range: AlertThresholds.criticalRange,
            isEnabled: $thresholds.criticalEnabled, percent: $thresholds.criticalPercent)
    }
}

private struct ThresholdRow: View {
    let title: String
    let color: Color
    let range: ClosedRange<Int>
    @Binding var isEnabled: Bool
    @Binding var percent: Int

    var body: some View {
        HStack(spacing: 12) {
            Toggle(title, isOn: $isEnabled)
                .toggleStyle(.checkbox)
                .frame(width: 80, alignment: .leading)
            Group {
                // Rounded here rather than with `step:`, which draws a tick mark for every percent.
                Slider(
                    value: Binding(get: { Double(percent) }, set: { percent = Int($0.rounded()) }),
                    in: Double(range.lowerBound)...Double(range.upperBound)
                )
                .tint(color)
                .labelsHidden()
                .accessibilityLabel("\(title) level")
                Text("\(percent)%").monospacedDigit().frame(width: 40, alignment: .trailing)
                Stepper("\(title) level", value: $percent, in: range).labelsHidden()
            }
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.5)
        }
    }
}
