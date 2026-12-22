import AppKit
import SwiftUI

/// The settings window: the app's identity on the left; on the right one card per percentage metric,
/// then appearance.
struct AlertSettingsView: View {
    static let windowID = "settings"
    /// The hidden title bar still insets the content; it serves as the top margin.
    private static let titleBarHeight: CGFloat = 32

    let store: MetricsStore
    @Bindable var settings: AlertSettings
    @State private var isPointerOverWindowButtons = false

    var body: some View {
        HStack(spacing: 0) {
            AppIdentity()
                .padding(.bottom, Self.titleBarHeight)
                .frame(width: 190)
                .frame(maxHeight: .infinity)
                .background(.quinary)
            VStack(spacing: 12) {
                ForEach(AlertMetric.allCases) { metric in
                    MetricCard(
                        name: metric.name, current: store.percent(of: metric),
                        thresholds: Binding(get: { settings[metric] }, set: { settings[metric] = $0 }))
                }
                AppearanceCard(showsStripes: $settings.showsStripes)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .frame(width: 510)
        }
        .fixedSize()
        // The title bar is hidden and its buttons show only while the pointer is in their corner.
        .overlay {
            Color.clear
                .frame(width: 90, height: 40)
                .contentShape(Rectangle())
                .onHover { isPointerOverWindowButtons = $0 }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .ignoresSafeArea()
        }
        .background(WindowButtonFader(isVisible: isPointerOverWindowButtons))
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

private struct AppIdentity: View {
    private var version: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    var body: some View {
        VStack(spacing: 4) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 112, height: 112)
                .accessibilityHidden(true)
            Text("Stats").font(.title2.weight(.semibold))
            if let version {
                Text("Version \(version)").font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

private struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quinary, in: RoundedRectangle(cornerRadius: 10))
    }
}

private struct MetricCard: View {
    let name: String
    let current: Double?
    @Binding var thresholds: AlertThresholds

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(name).font(.headline)
                    Spacer()
                    Text("Now \(Format.percent(current))").monospacedDigit().foregroundStyle(.secondary)
                }
                ThresholdBar(thresholds: $thresholds, current: current)
                HStack(spacing: 18) {
                    LevelControl(
                        title: "Warning", range: AlertThresholds.warningRange,
                        isEnabled: $thresholds.warningEnabled, percent: $thresholds.warningPercent)
                    LevelControl(
                        title: "Critical", range: AlertThresholds.criticalRange,
                        isEnabled: $thresholds.criticalEnabled, percent: $thresholds.criticalPercent)
                    Spacer()
                    Toggle("Notify", isOn: $thresholds.notifies)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .disabled(!thresholds.isEnabled)
                        .accessibilityLabel("\(name) notifications")
                }
            }
        }
    }
}

private struct LevelControl: View {
    let title: String
    let range: ClosedRange<Int>
    @Binding var isEnabled: Bool
    @Binding var percent: Int

    var body: some View {
        HStack(spacing: 6) {
            Toggle(title, isOn: $isEnabled).toggleStyle(.checkbox)
            HStack(spacing: 2) {
                Text("\(percent)%").monospacedDigit().frame(width: 38, alignment: .trailing)
                Stepper("\(title) level", value: $percent, in: range).labelsHidden().controlSize(.small)
            }
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.4)
        }
    }
}

private struct AppearanceCard: View {
    @Binding var showsStripes: Bool

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Appearance").font(.headline)
                    Spacer()
                    Toggle("Hazard stripes", isOn: $showsStripes).toggleStyle(.switch).controlSize(.mini)
                }
                // The real menubar cards, so the switch shows its effect right away.
                HStack(spacing: 8) {
                    AlertCard(text: "WARNING MEM 82%", isCritical: false, isFlashLit: true, showsStripes: showsStripes)
                    AlertCard(text: "CRITICAL SSD 96%", isCritical: true, isFlashLit: true, showsStripes: showsStripes)
                }
                .accessibilityHidden(true)
            }
        }
    }
}
