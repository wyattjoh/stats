import AppKit
import SwiftUI

@main
struct StatsApp: App {
    var body: some Scene {
        MenuBarExtra {
            Divider()
            LaunchAtLoginToggle()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        } label: {
            Text("Stats")
        }
        .menuBarExtraStyle(.menu)
    }
}
