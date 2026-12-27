import Foundation
import os
import UserNotifications

final class LiveNotificationScheduler: NotificationScheduling {
    private static let log = Logger.retroSnap("reminder")
    private static let identifier = "darkroom"

    func requestAccess(completion: @escaping @MainActor (Bool) -> Void) {
        Task {
            let isAllowed = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            completion(isAllowed ?? false)
        }
    }

    func schedule(title: String, message: String, at date: Date, calendar: Calendar) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = message
        let when = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let request = UNNotificationRequest(
            identifier: Self.identifier, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
        )
        Task {
            do {
                try await UNUserNotificationCenter.current().add(request)
            } catch {
                Self.log.error("The reminder could not be set: \(error.localizedDescription)")
            }
        }
    }

    func cancel() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
        center.removeDeliveredNotifications(withIdentifiers: [Self.identifier])
    }
}
