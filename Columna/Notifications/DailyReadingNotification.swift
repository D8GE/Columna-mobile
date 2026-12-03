import Foundation
import UserNotifications

/// Injectable clearing + scheduling surface so unit tests can assert
/// pending/delivered removals without talking to the system center.
protocol DailyReadingNotificationCenter: AnyObject {
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
    func removeDeliveredNotifications(withIdentifiers identifiers: [String])
    func add(_ request: UNNotificationRequest) async throws
}

extension UNUserNotificationCenter: DailyReadingNotificationCenter {}

enum DailyReadingNotification {
    static let minutesKey = "readingReminderMinutes"
    /// Legacy single repeating request id (pre per-day schedule). Cleared on reschedule.
    static let identifier = "columna.daily-sitting"
    static let identifierPrefix = "columna.daily-sitting."
    /// Rolling window of dated non-repeating requests. Refilled on launch / foreground / time change.
    static let scheduleHorizonDays = 14

    /// Injected in tests; production always uses `UNUserNotificationCenter.current()`.
    static var center: DailyReadingNotificationCenter = UNUserNotificationCenter.current()

    static func resetCenter() {
        center = UNUserNotificationCenter.current()
    }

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

    static func identifier(for day: Date, calendar: Calendar = .current) -> String {
        identifierPrefix + ReadingStreak.dayKey(for: day, calendar: calendar)
    }

    static func isDailyReminderIdentifier(_ identifier: String) -> Bool {
        identifier == Self.identifier || identifier.hasPrefix(identifierPrefix)
    }

    /// Shared helper (Solace `TaskReminderNotifications.removePendingAndDelivered`):
    /// drop both pending requests and already-delivered banners for the given ids.
    static func removePendingAndDelivered(identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    /// Clears today's delivered banner and pending request without touching other days.
    static func clearToday(
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        let todayID = identifier(for: now, calendar: calendar)
        removePendingAndDelivered(identifiers: [todayID, identifier])
    }

    /// Complete-reading path: clear today's delivered + pending, then refill the
    /// future dated window (today skipped because the streak snapshot is complete).
    static func handleCompletion(
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) async {
        clearToday(now: now, calendar: calendar)
        await schedule(now: now, calendar: calendar, defaults: defaults)
    }

    static func requestAndSchedule(minutes: Int) async {
        let systemCenter = UNUserNotificationCenter.current()
        let granted: Bool
        do {
            granted = try await systemCenter.requestAuthorization(options: [.alert, .sound])
        } catch {
            return
        }
        guard granted else { return }
        await schedule(minutes: minutes)
    }

    static func syncOnLaunch() async {
        let minutes = storedMinutes()
        let status = await UNUserNotificationCenter.current().notificationSettings()
        switch status.authorizationStatus {
        case .notDetermined:
            await requestAndSchedule(minutes: minutes)
        case .authorized, .provisional, .ephemeral:
            await schedule(minutes: minutes)
        default:
            removePendingAndDelivered(identifiers: managedIdentifiers())
            await StreakNightNotification.removePending()
        }
    }

    /// Rebuilds a rolling window of dated, non-repeating daily reminders.
    /// Skips today when the sitting is already complete or the reminder time has passed.
    static func schedule(
        minutes: Int? = nil,
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) async {
        let value = clamped(minutes ?? storedMinutes(in: defaults))
        let completedToday = ReadingStreak.snapshot(
            now: now,
            calendar: calendar,
            defaults: defaults
        ).completedToday

        removePendingAndDelivered(identifiers: managedIdentifiers(now: now, calendar: calendar))

        let content = makeContent()
        let hour = value / 60
        let minute = value % 60

        for offset in 0..<scheduleHorizonDays {
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else {
                continue
            }
            guard let fire = fireDate(on: day, hour: hour, minute: minute, calendar: calendar) else {
                continue
            }
            if fire <= now { continue }
            if offset == 0, completedToday { continue }

            let request = UNNotificationRequest(
                identifier: identifier(for: day, calendar: calendar),
                content: content,
                trigger: UNCalendarNotificationTrigger(
                    dateMatching: calendar.dateComponents(
                        [.year, .month, .day, .hour, .minute],
                        from: fire
                    ),
                    repeats: false
                )
            )
            try? await center.add(request)
        }

        await StreakNightNotification.sync(now: now, calendar: calendar, defaults: defaults)
    }

    /// Kept for call sites / tests that still name the old entry point.
    static func addRequest(minutes: Int) async {
        await schedule(minutes: minutes)
    }

    static func makeContent() -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Time to sit down"
        content.body = "Today’s sitting is waiting — a few minutes with the Catechism."
        content.sound = .default
        content.userInfo = ReadingLaunch.userInfo
        return content
    }

    /// Identifiers this feature owns: legacy repeating id + rolling dated window around `now`.
    static func managedIdentifiers(
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [String] {
        var ids = [identifier]
        for offset in -1..<scheduleHorizonDays {
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else {
                continue
            }
            ids.append(identifier(for: day, calendar: calendar))
        }
        return ids
    }

    private static func fireDate(
        on day: Date,
        hour: Int,
        minute: Int,
        calendar: Calendar
    ) -> Date? {
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components)
    }

    private static func clamped(_ minutes: Int) -> Int {
        min(max(minutes, 0), (24 * 60) - 1)
    }
}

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

        let content = makeContent()

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await center.add(request)
    }

    static func makeContent() -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "The flame is waiting"
        content.body = "You haven’t finished today’s reading. A few minutes keeps your streak going."
        content.sound = .default
        content.userInfo = ReadingLaunch.userInfo
        return content
    }
}
