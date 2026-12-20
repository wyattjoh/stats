import AppKit
import Observation
import ServiceManagement
import SwiftUI

enum LaunchAtLogin {
    /// Only an enabled login item counts as on. `.requiresApproval` means the
    /// user switched it off in System Settings, so it will not launch at login.
    static func isOn(for status: SMAppService.Status) -> Bool {
        status == .enabled
    }
}

/// Mirrors `SMAppService.mainApp`. The service is the source of truth: state is
/// re-read every time a menu opens and after every register or unregister.
@Observable
@MainActor
final class LaunchAtLoginModel {
    private(set) var isOn = false
    @ObservationIgnored private var menuObserver: Task<Void, Never>?

    init() {
        refresh()
        menuObserver = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSMenu.didBeginTrackingNotification) {
                self?.refresh()
            }
        }
    }

    deinit {
        menuObserver?.cancel()
    }

    func refresh() {
        isOn = LaunchAtLogin.isOn(for: SMAppService.mainApp.status)
    }

    func setOn(_ newValue: Bool) {
        do {
            if newValue {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Stats: launch at login \(newValue ? "register" : "unregister") failed: \(error)")
        }
        refresh()
    }
}

struct LaunchAtLoginToggle: View {
    /// Owned by the app, so re-creating this view never builds another model.
    let model: LaunchAtLoginModel

    var body: some View {
        Toggle(
            "Launch at Login",
            isOn: Binding(get: { model.isOn }, set: { model.setOn($0) })
        )
    }
}
