import AppKit
import SwiftUI

/// The settings window: the app's identity on the left; on the right one card per percentage metric,
/// then appearance and general options.
struct AlertSettingsView: View {
    static let windowID = "settings"
    /// The hidden title bar still insets the content; it serves as the top margin.
    private static let titleBarHeight: CGFloat = 32

    let store: MetricsStore
    @Bindable var settings: AlertSettings
    let launchAtLogin: LaunchAtLoginModel
    let permission: NotificationPermission

    private var wantsNotifications: Bool {
        AlertMetric.allCases.contains { settings[$0].isEnabled && settings[$0].notifies }
    }

    var body: some View {
        HStack(spacing: 0) {
            AppIdentity()
                .padding(.bottom, Self.titleBarHeight)
                .frame(width: 190)
                .frame(maxHeight: .infinity)
                .background(.quinary)
            VStack(spacing: 12) {
                if wantsNotifications {
                    NotificationNotice(permission: permission)
                }
                ForEach(AlertMetric.allCases) { metric in
                    MetricCard(
                        name: metric.name, current: store.percent(of: metric),
                        thresholds: Binding(get: { settings[metric] }, set: { settings[metric] = $0 }))
                }
                AppearanceCard(showsStripes: $settings.showsStripes)
                GeneralCard(delay: $settings.delay, launchAtLogin: launchAtLogin)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .frame(width: 510)
        }
        .fixedSize()
        .task { await permission.refresh() }
        // Both can be changed in System Settings while this window is open.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            launchAtLogin.refresh()
            Task { await permission.refresh() }
        }
    }
}

/// Opens the settings window, or brings it back if it is already open.
struct SettingsButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Settings\u{2026}") {
            openWindow(id: AlertSettingsView.windowID)
            Self.bringWindowToFront()
        }
        .keyboardShortcut(",")
    }

    /// macOS can ignore a menubar-only app's request to become active, and then keeps even
    /// `orderFrontRegardless()` windows behind the active app's. A floating window is exempt, so this
    /// one floats for a moment and then goes back to being a normal window, already in front.
    /// Deferred, because the window may not exist yet and the menu is still closing.
    static func bringWindowToFront() {
        Task { @MainActor in
            guard
                let window = NSApplication.shared.windows.first(where: {
                    $0.identifier?.rawValue == AlertSettingsView.windowID
                })
            else { return }
            // Without this, a window left open on another Space would stay there.
            window.collectionBehavior.insert(.moveToActiveSpace)
            window.deminiaturize(nil)
            window.level = .floating
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
            NSApplication.shared.activate(ignoringOtherApps: true)
            try? await Task.sleep(for: .milliseconds(300))
            window.level = .normal
        }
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

/// Shown only while macOS would drop the notifications the user switched on.
private struct NotificationNotice: View {
    let permission: NotificationPermission

    var body: some View {
        switch permission.status {
        case nil, .allowed: EmptyView()
        case .notAsked:
            notice("Stats needs permission to send notifications.", button: "Allow\u{2026}") {
                Task { await permission.request() }
            }
        case .blocked:
            notice("macOS is blocking notifications from Stats.", button: "Open System Settings") {
                permission.openSystemSettings()
            }
        }
    }

    private func notice(_ text: String, button: String, action: @escaping () -> Void) -> some View {
        Card {
            HStack {
                Label {
                    Text(text)
                } icon: {
                    Image(systemName: "bell.slash.fill").foregroundStyle(AlertColor.warning)
                }
                Spacer()
                Button(button, action: action)
            }
        }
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

private struct GeneralCard: View {
    @Binding var delay: AlertDelay
    let launchAtLogin: LaunchAtLoginModel

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("General").font(.headline)
                    Spacer()
                    LaunchAtLoginToggle(model: launchAtLogin).toggleStyle(.switch).controlSize(.mini)
                }
                Picker("Alert when a stat stays over its level for", selection: $delay) {
                    ForEach(AlertDelay.allCases) { Text($0.name).tag($0) }
                }
                .fixedSize()
            }
        }
    }
}
