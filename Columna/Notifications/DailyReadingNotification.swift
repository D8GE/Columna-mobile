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
        StreakNightNotification.clearToday(now: now, calendar: calendar)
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
            StreakNightNotification.removePendingAndDelivered()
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

        let upcoming = upcomingSittings(in: defaults)
        let hour = value / 60
        let minute = value % 60
        var scheduledIndex = 0

        for offset in 0..<scheduleHorizonDays {
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else {
                continue
            }
            guard let fire = fireDate(on: day, hour: hour, minute: minute, calendar: calendar) else {
                continue
            }
            if fire <= now { continue }
            if offset == 0, completedToday { continue }

            let sittingIndex = upcoming.nextIndex + scheduledIndex
            let sitting = upcoming.days.indices.contains(sittingIndex)
                ? upcoming.days[sittingIndex]
                : nil
            let content = makeContent(for: sitting, text: upcoming.text)
            scheduledIndex += 1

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

    static func makeContent(
        for sitting: CurriculumDay? = nil,
        text: ReadingText = .catechism
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Time to sit down"
        if let sitting {
            switch text {
            case .catechism:
                content.body = "Day \(sitting.day): \(formattedCatechismTitle(for: sitting))"
            case .bible:
                content.body = "\(sitting.title) — a few minutes with Scripture."
            }
        } else {
            switch text {
            case .catechism:
                content.body = "Today’s sitting is waiting — a few minutes with the Catechism."
            case .bible:
                content.body = "Today’s sitting is waiting — a few minutes with Scripture."
            }
        }
        content.sound = .default
        content.userInfo = ReadingLaunch.userInfo
        return content
    }

    static func upcomingSittings(
        in defaults: UserDefaults = .standard
    ) -> (text: ReadingText, days: [CurriculumDay], nextIndex: Int) {
        let text = ReadingCourse.storedText(in: defaults)
        switch text {
        case .catechism:
            let prayerFirst = JourneyPartOrder.startsWithChristianPrayer(in: defaults)
            let days = CatechismCatalog.orderedDays(prayerFirst: prayerFirst)
            let completed: Int
            if defaults === UserDefaults.standard {
                completed = JourneyProgress.completedDay(in: defaults)
            } else {
                let done = JourneyProgress.completedCanonicalDays(in: defaults)
                var count = 0
                for sitting in days {
                    guard done.contains(sitting.canonicalDay) else { break }
                    count += 1
                }
                completed = count
            }
            return (.catechism, days, completed)
        case .bible:
            let days = BibleCatalog.days(chaptersPerDay: BibleChaptersPerDay.current(in: defaults))
            let completed = BibleCourse.completedDay(in: defaults)
            return (.bible, days, completed)
        }
    }

    static func formattedCatechismTitle(for sitting: CurriculumDay) -> String {
        let trimmed = sitting.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.caseInsensitiveCompare("IN BRIEF") == .orderedSame {
            let part = sitting.part.trimmingCharacters(in: .whitespacesAndNewlines)
            return part.isEmpty ? "In Brief" : "\(part) — In Brief"
        }
        let stripped = stripLeadingRomanNumeral(from: trimmed)
        return stripped.isEmpty ? trimmed : stripped
    }

    private static func stripLeadingRomanNumeral(from title: String) -> String {
        guard let dotIndex = title.firstIndex(of: ".") else { return title }
        let prefix = title[..<dotIndex]
        guard !prefix.isEmpty, prefix.allSatisfy({ "IVXLCDM".contains($0) }) else {
            return title
        }
        let afterDot = title.index(after: dotIndex)
        guard afterDot < title.endIndex, title[afterDot] == " " else {
            return title
        }
        return title[afterDot...].trimmingCharacters(in: .whitespaces)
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
    /// Legacy single request id (pre per-day schedule). Cleared on reschedule.
    static let identifier = "columna.streak-night"
    static let identifierPrefix = "columna.streak-night."
    static let scheduleHorizonDays = DailyReadingNotification.scheduleHorizonDays
    static let hour = 22
    static let minute = 0
    static let streakMentionThreshold = 3

    static var center: DailyReadingNotificationCenter {
        DailyReadingNotification.center
    }

    static func identifier(for day: Date, calendar: Calendar = .current) -> String {
        identifierPrefix + ReadingStreak.dayKey(for: day, calendar: calendar)
    }

    static func isStreakNightIdentifier(_ identifier: String) -> Bool {
        identifier == Self.identifier || identifier.hasPrefix(identifierPrefix)
    }

    static func removePendingAndDelivered(identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    static func removePendingAndDelivered(
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        removePendingAndDelivered(identifiers: managedIdentifiers(now: now, calendar: calendar))
    }

    /// Clears today's delivered banner and pending request without touching other days.
    static func clearToday(
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        let todayID = identifier(for: now, calendar: calendar)
        removePendingAndDelivered(identifiers: [todayID, identifier])
    }

    static func sync(
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) async {
        if center === UNUserNotificationCenter.current() {
            let status = await UNUserNotificationCenter.current().notificationSettings()
            switch status.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                break
            default:
                return
            }
        }

        await schedule(now: now, calendar: calendar, defaults: defaults)
    }

    /// Rebuilds a rolling window of dated, non-repeating 10 PM streak reminders.
    /// Skips today when the sitting is already complete or 10 PM has passed, and evaluates
    /// each upcoming day's streak count and grace-day state against that day's fire date.
    static func schedule(
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) async {
        let completedToday = ReadingStreak.snapshot(
            now: now,
            calendar: calendar,
            defaults: defaults
        ).completedToday

        removePendingAndDelivered(identifiers: managedIdentifiers(now: now, calendar: calendar))

        let startOfToday = calendar.startOfDay(for: now)
        for offset in 0..<scheduleHorizonDays {
            guard let day = calendar.date(byAdding: .day, value: offset, to: startOfToday),
                  let fire = fireDate(on: day, calendar: calendar) else {
                continue
            }
            if fire <= now { continue }
            if offset == 0, completedToday { continue }

            let content = contentForFireDate(fire, calendar: calendar, defaults: defaults)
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
    }

    static func contentForFireDate(
        _ fire: Date,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> UNMutableNotificationContent {
        let snapshot = ReadingStreak.snapshot(
            now: fire,
            calendar: calendar,
            defaults: defaults
        )
        return makeContent(
            streakCount: snapshot.count,
            isInGracePeriod: snapshot.isInGracePeriod
        )
    }

    static func removePending(
        now: Date = .now,
        calendar: Calendar = .current
    ) async {
        removePendingAndDelivered(now: now, calendar: calendar)
    }

    /// Identifiers this feature owns: legacy id + rolling dated window around `now`.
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

    private static func fireDate(on day: Date, calendar: Calendar) -> Date? {
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components)
    }

    static func makeContent(
        streakCount: Int = 0,
        isInGracePeriod: Bool = false
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        if isInGracePeriod {
            content.title = "Keep the flame lit"
            if streakCount >= streakMentionThreshold {
                content.body = "Yesterday slipped by — a quick sitting today keeps your \(streakCount)-day flame lit."
            } else {
                content.body = "Yesterday slipped by — a quick sitting today keeps your flame lit."
            }
        } else {
            content.title = "The flame is waiting"
            if streakCount >= streakMentionThreshold {
                content.body = "You haven’t finished today’s reading. A few minutes keeps your \(streakCount)-day streak going."
            } else {
                content.body = "You haven’t finished today’s reading. A few minutes keeps your streak going."
            }
        }
        content.sound = .default
        content.userInfo = ReadingLaunch.userInfo
        return content
    }
}
