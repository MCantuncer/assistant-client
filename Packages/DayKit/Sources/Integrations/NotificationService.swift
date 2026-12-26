import Foundation
import UserNotifications

/// Local notifications: morning plan and evening review.
public enum NotificationService {
    public static func requestAndSchedule(morning: Int = 7 * 60 + 30, evening: Int = 21 * 60 + 30) async {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        guard granted else { return }
        await schedule(morning: morning, evening: evening)
    }

    public static func schedule(morning: Int, evening: Int) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["morning", "evening"])
        try? await center.add(request(id: "morning", minute: morning, title: "Your Day Is Ready", body: "See what's first and keep your streak going."))
        try? await center.add(request(id: "evening", minute: evening, title: "Close Your Day", body: "Thirty seconds to wrap up today and see tomorrow."))
    }

    /// Title and body are keys in the app's string catalog. iOS looks them up when the notification
    /// shows, so a repeating reminder follows a later change of language.
    private static func request(id: String, minute: Int, title: String, body: String) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = NSString.localizedUserNotificationString(forKey: title, arguments: nil)
        content.body = NSString.localizedUserNotificationString(forKey: body, arguments: nil)
        content.sound = .default
        var components = DateComponents()
        components.hour = minute / 60
        components.minute = minute % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }
}
