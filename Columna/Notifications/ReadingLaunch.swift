import Combine
import Foundation
import UserNotifications

enum ReadingLaunch {
    static let userInfoKey = "columna.startReading"
    static let widgetURL = ColumnaWidgetDeepLink.startReadingURL

    static var userInfo: [AnyHashable: Any] {
        [userInfoKey: true]
    }

    /// A tap on a reading reminder asks the app to open the next sitting.
    /// Dismissing the notification, or tapping anything else, does not.
    static func requestsStart(
        identifier: String,
        userInfo: [AnyHashable: Any],
        actionIdentifier: String
    ) -> Bool {
        guard actionIdentifier == UNNotificationDefaultActionIdentifier else { return false }
        if DailyReadingNotification.isDailyReminderIdentifier(identifier)
            || StreakNightNotification.isStreakNightIdentifier(identifier) {
            return true
        }
        if let value = userInfo[userInfoKey] as? Bool { return value }
        if let number = userInfo[userInfoKey] as? NSNumber { return number.boolValue }
        return false
    }

    /// A tap on the Home Screen or Lock Screen streak widget opens the next sitting.
    static func requestsStart(url: URL) -> Bool {
        url.scheme?.lowercased() == ColumnaWidgetDeepLink.scheme
            && url.host?.lowercased() == ColumnaWidgetDeepLink.startReadingHost
    }
}

final class PendingReadingLaunch: ObservableObject {
    static let shared = PendingReadingLaunch()

    /// Increments once per notification tap that should open the next reading.
    @Published private(set) var generation = 0

    func request() {
        dispatchPrecondition(condition: .onQueue(.main))
        generation += 1
    }
}

final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let shouldStart = ReadingLaunch.requestsStart(
            identifier: response.notification.request.identifier,
            userInfo: response.notification.request.content.userInfo,
            actionIdentifier: response.actionIdentifier
        )
        if shouldStart {
            let request = { PendingReadingLaunch.shared.request() }
            if Thread.isMainThread {
                request()
            } else {
                DispatchQueue.main.sync(execute: request)
            }
        }
        completionHandler()
    }
}
