import AppKit
import SwiftUI

@main
struct StatsApp: App {
    @State private var store: MetricsStore
    @State private var settings: AlertSettings
    @State private var alerts: AlertMonitor
    @State private var launchAtLogin = LaunchAtLoginModel()

    init() {
        let store = MetricsStore()
        store.start()
        let settings = AlertSettings()
        let alerts = AlertMonitor(store: store, settings: settings)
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
            LaunchAtLoginToggle(model: launchAtLogin)
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        } label: {
            MenuBarLabel(store: store, alerts: alerts)
        }
        .menuBarExtraStyle(.menu)

        Window("Stats Settings", id: AlertSettingsView.windowID) {
            AlertSettingsView(store: store, settings: settings)
        }
        .windowResizability(.contentSize)
        // Opens only from the menu, never at launch.
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
    }
}
