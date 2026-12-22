import Foundation
import UserNotifications

/// Posts alerts to Notification Center. macOS asks for permission when the first alert is posted;
/// after that, notifications are switched on and off in System Settings > Notifications.
@MainActor
final class AlertNotifier: NSObject, UNUserNotificationCenterDelegate {
    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func post(_ metric: AlertMetric, level: AlertLevel, percent: Double?) {
        let content = UNMutableNotificationContent()
        content.title = Format.alertTitle(metric, level: level)
        content.body = Format.alertBody(metric, percent: percent)
        content.sound = level == .critical ? .default : nil
        // One identifier per metric, so a critical alert replaces that metric's earlier warning.
        let request = UNNotificationRequest(
            identifier: "alert.\(metric.rawValue)", content: content, trigger: nil)
        Task {
            do {
                let center = UNUserNotificationCenter.current()
                guard try await center.requestAuthorization(options: [.alert, .sound]) else { return }
                try await center.add(request)
            } catch {
                NSLog("Stats: posting an alert notification failed: \(error)")
            }
        }
    }

    /// Shows the banner even while the settings window has focus; by default macOS hides it then.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
