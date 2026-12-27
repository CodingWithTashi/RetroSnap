import Foundation

/// The system's notifications, as far as the reminder needs them.
protocol NotificationScheduling: AnyObject {
    func requestAccess(completion: @escaping @MainActor (Bool) -> Void)
    /// Replaces the reminder that is set, if there is one.
    func schedule(title: String, message: String, at date: Date, calendar: Calendar)
    func cancel()
}

/// One quiet notification the evening after the app was last used, and only while sheets are waiting.
/// It never repeats, and opening the app calls it off.
final class DarkroomReminder {
    static let hour = 19

    private let settings: any SettingsStoring
    private let photos: any PhotoStoring
    private let notifications: any NotificationScheduling
    private let clock: any DateProviding
    private let toasts: ToastCenter

    init(
        settings: any SettingsStoring, photos: any PhotoStoring, notifications: any NotificationScheduling,
        clock: any DateProviding, toasts: ToastCenter
    ) {
        self.settings = settings
        self.photos = photos
        self.notifications = notifications
        self.clock = clock
        self.toasts = toasts
    }

    var isOn: Bool {
        settings.darkroomReminder
    }

    func turnOn() {
        notifications.requestAccess { [settings, toasts] isAllowed in
            settings.darkroomReminder = isAllowed
            if !isAllowed {
                toasts.show("Notifications are off for RetroSnap")
            }
        }
    }

    func turnOff() {
        settings.darkroomReminder = false
        notifications.cancel()
    }

    func appLeft() {
        let count = photos.waitingSheets.count
        let today = clock.calendar.startOfDay(for: clock.now)
        guard isOn, count > 0,
              let tomorrow = clock.calendar.date(byAdding: .day, value: 1, to: today),
              let evening = clock.calendar.date(bySettingHour: Self.hour, minute: 0, second: 0, of: tomorrow)
        else { return }
        notifications.schedule(
            title: "The red light is on",
            message: count == 1 ? "A photo is waiting to be developed." : "\(count) photos are waiting to be developed.",
            at: evening, calendar: clock.calendar
        )
    }

    func appOpened() {
        notifications.cancel()
    }
}
