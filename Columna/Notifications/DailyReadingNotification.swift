//
//  DailyReadingNotification.swift
//  Columna
//
//  One local reminder each day, at the hour chosen in onboarding or Settings.
//

import Foundation
import UserNotifications

enum DailyReadingNotification {
    static let minutesKey = "readingReminderMinutes"
    static let identifier = "columna.daily-sitting"

    static func storedMinutes(in defaults: UserDefaults = .standard) -> Int {
        if defaults.object(forKey: minutesKey) != nil {
            return clamped(defaults.integer(forKey: minutesKey))
        }
        if let raw = defaults.string(forKey: JourneyProgress.readingMomentKey),
           let moment = ReadingMoment(rawValue: raw) {
            let minutes = moment.defaultReminderMinutes
            defaults.set(minutes, forKey: minutesKey)
            return minutes
        }
        return ReadingMoment.morning.defaultReminderMinutes
    }

    static func date(from minutes: Int, calendar: Calendar = .current) -> Date {
        let value = clamped(minutes)
        return calendar.date(from: DateComponents(hour: value / 60, minute: value % 60)) ?? .now
    }

    static func minutes(from date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return clamped((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
    }

    static func formattedTime(_ minutes: Int) -> String {
        date(from: minutes).formatted(date: .omitted, time: .shortened)
    }

    static func requestAndSchedule(minutes: Int) async {
        let center = UNUserNotificationCenter.current()
        let granted: Bool
        do {
            granted = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            return
        }
        guard granted else { return }
        await addRequest(minutes: minutes)
    }

    /// Re-schedules when already allowed; asks once if the system has never decided.
    static func syncOnLaunch() async {
        let minutes = storedMinutes()
        let status = await UNUserNotificationCenter.current().notificationSettings()
        switch status.authorizationStatus {
        case .notDetermined:
            await requestAndSchedule(minutes: minutes)
        case .authorized, .provisional, .ephemeral:
            await addRequest(minutes: minutes)
        default:
            break
        }
    }

    static func addRequest(minutes: Int) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        let content = UNMutableNotificationContent()
        content.title = "Time to sit down"
        content.body = "Today’s sitting is waiting — a few minutes with the Catechism."
        content.sound = .default

        let value = clamped(minutes)
        var components = DateComponents()
        components.hour = value / 60
        components.minute = value % 60

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await center.add(request)
    }

    private static func clamped(_ minutes: Int) -> Int {
        min(max(minutes, 0), (24 * 60) - 1)
    }
}
