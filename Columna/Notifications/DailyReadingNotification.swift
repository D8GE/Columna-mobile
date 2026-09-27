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
            await StreakNightNotification.removePending()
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
        await StreakNightNotification.sync()
    }

    private static func clamped(_ minutes: Int) -> Int {
        min(max(minutes, 0), (24 * 60) - 1)
    }
}

/// A one-shot 10 PM nudge for a day that still has no completed sitting.
/// Separate from the repeating reminder the user picks in onboarding or Settings.
enum StreakNightNotification {
    static let identifier = "columna.streak-night"
    static let hour = 22
    static let minute = 0

    static func sync(
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings()
        switch status.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            break
        default:
            return
        }

        let completedToday = ReadingStreak.snapshot(
            now: now,
            calendar: calendar,
            defaults: defaults
        ).completedToday
        guard let fire = nextFireDate(completedToday: completedToday, now: now, calendar: calendar) else {
            return
        }
        await schedule(at: fire, center: center, calendar: calendar)
    }

    static func removePending() async {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    /// Tonight at 10 if today’s sitting is still open and 10 has not passed.
    /// Otherwise tomorrow at 10, which replaces a nudge the user already beat.
    static func nextFireDate(completedToday: Bool, now: Date, calendar: Calendar) -> Date? {
        guard let tonight = fireDate(daysFromToday: 0, now: now, calendar: calendar) else { return nil }
        if !completedToday, now < tonight {
            return tonight
        }
        return fireDate(daysFromToday: 1, now: now, calendar: calendar)
    }

    private static func fireDate(daysFromToday: Int, now: Date, calendar: Calendar) -> Date? {
        guard let day = calendar.date(byAdding: .day, value: daysFromToday, to: calendar.startOfDay(for: now)) else {
            return nil
        }
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components)
    }

    private static func schedule(at fire: Date, center: UNUserNotificationCenter, calendar: Calendar) async {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        let content = UNMutableNotificationContent()
        content.title = "The flame is waiting"
        content.body = "You haven’t finished today’s reading. A few minutes keeps your streak going."
        content.sound = .default

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await center.add(request)
    }
}
