import AppKit
import SwiftUI

@main
struct StatsApp: App {
    @State private var store: MetricsStore
    @State private var settings: AlertSettings
    @State private var alerts: AlertMonitor
    @State private var launchAtLogin = LaunchAtLoginModel()
    @State private var permission = NotificationPermission()

    init() {
        let store = MetricsStore()
        store.start()
        let settings = AlertSettings()
        // The unit tests are hosted in this app and must not post notifications or ask for permission.
        let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let alerts = AlertMonitor(
            store: store, settings: settings, notifier: isTesting ? nil : AlertNotifier())
        alerts.start()
        _store = State(initialValue: store)
        _settings = State(initialValue: settings)
        _alerts = State(initialValue: alerts)
    }

    var body: some Scene {
        MenuBarExtra {
            MetricRows(store: store)
            Divider()
            SettingsButton()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        } label: {
            MenuBarLabel(store: store, alerts: alerts, settings: settings)
        }
        .menuBarExtraStyle(.menu)

        Window("Stats Settings", id: AlertSettingsView.windowID) {
            AlertSettingsView(
                store: store, settings: settings, launchAtLogin: launchAtLogin, permission: permission)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        // Opens only from the menu, never at launch.
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
    }
}
