import Foundation
import Observation
import UserNotifications

/// The one daily reminder, as a repeating local notification at the hour the person chose.
@Observable
final class Reminders {
    static let id = "bi.daily-reminder"

    /// True once the person has said no to notifications; the hour is kept but nothing arrives.
    private(set) var isDenied = false

    private let center = UNUserNotificationCenter.current()

    /// Replaces the scheduled reminder with one at `hour`, or removes it when `hour` is nil.
    /// Asks for permission only when `ask` is true, so a launch never shows the prompt.
    func apply(hour: Int?, ask: Bool) async {
        center.removePendingNotificationRequests(withIdentifiers: [Self.id])
        guard let hour, let trigger = Self.trigger(hour: hour) else { return }

        var status = await center.notificationSettings().authorizationStatus
        if status == .notDetermined, ask {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            status = await center.notificationSettings().authorizationStatus
        }
        isDenied = status == .denied
        guard status == .authorized || status == .provisional else { return }

        let content = UNMutableNotificationContent()
        content.title = "bi'"
        content.body = "Bugünün bi' şeyini yapma zamanı."
        content.sound = .default
        try? await center.add(UNNotificationRequest(identifier: Self.id, content: content, trigger: trigger))
    }

    /// Every day at hour:00. Nil for an hour outside 0...23.
    static func trigger(hour: Int) -> UNCalendarNotificationTrigger? {
        guard (0...23).contains(hour) else { return nil }
        return UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: 0), repeats: true)
    }
}
