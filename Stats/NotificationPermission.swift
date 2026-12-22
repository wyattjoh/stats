import AppKit
import Observation
import UserNotifications

/// Whether macOS lets Stats show notifications. The system is the source of truth: re-read whenever
/// the settings window appears or the app becomes active, never cached beyond that.
@Observable
@MainActor
final class NotificationPermission {
    enum Status {
        case allowed
        case notAsked
        case blocked
    }

    /// nil until first read.
    private(set) var status: Status?

    func refresh() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        status =
            switch settings.authorizationStatus {
            case .notDetermined: .notAsked
            case .denied: .blocked
            default: settings.alertSetting == .disabled ? .blocked : .allowed
            }
    }

    func request() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await refresh()
    }

    func openSystemSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)")
        else { return }
        NSWorkspace.shared.open(url)
    }
}
