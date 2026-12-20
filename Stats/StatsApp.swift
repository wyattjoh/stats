import AppKit
import SwiftUI

@main
struct StatsApp: App {
    @State private var store: MetricsStore

    init() {
        let store = MetricsStore()
        store.start()
        _store = State(initialValue: store)
    }

    var body: some Scene {
        MenuBarExtra {
            MetricRows(store: store)
            Divider()
            LaunchAtLoginToggle()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        } label: {
            MenuBarLabel(store: store)
        }
        .menuBarExtraStyle(.menu)
    }
}
