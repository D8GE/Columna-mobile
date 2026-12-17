import Foundation

enum ReadingStreak {
    static let completionDaysKey = "readingCompletionDays"
    static let gracePromptDayKey = "streakGracePromptDay"
    static let welcomeBackPromptDayKey = "streakWelcomeBackPromptDay"

    struct Snapshot {
        let count: Int
        let longestStreak: Int
        let completedDays: [Date]
        let completedToday: Bool
        let isInGracePeriod: Bool

        var isReturningAfterBreak: Bool {
            count == 0 && !completedDays.isEmpty
        }
    }

    static func recordCompletion(
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) {
        let today = calendar.startOfDay(for: now)
        var days = storedDays(defaults: defaults, calendar: calendar)
        if days.contains(where: { calendar.isDate($0, inSameDayAs: today) }) {
            return
        }
        days.append(today)
        save(days, in: defaults)
        if defaults === UserDefaults.standard {
            WidgetSync.sync(from: defaults, now: now)
        }
        Task {
            await DailyReadingNotification.handleCompletion(
                now: now,
                calendar: calendar,
                defaults: defaults
            )
        }
    }

    static func reset(in defaults: UserDefaults = .standard) {
        defaults.set("", forKey: completionDaysKey)
        defaults.set("", forKey: gracePromptDayKey)
        defaults.set("", forKey: welcomeBackPromptDayKey)
        if defaults === UserDefaults.standard {
            WidgetSync.sync(from: defaults)
        }
        Task {
            await DailyReadingNotification.schedule(defaults: defaults)
        }
    }

    static func snapshot(
        stored: String? = nil,
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Snapshot {
        let days = storedDays(from: stored, defaults: defaults, calendar: calendar)
        let unique = Set(days.map { calendar.startOfDay(for: $0) })
        let today = calendar.startOfDay(for: now)
        let latest = unique.max()
        let gap: Int = {
            guard let latest else { return .max }
            return calendar.dateComponents([.day], from: latest, to: today).day ?? .max
        }()
        let completedToday = unique.contains(today)
        let count = currentCount(from: unique, gap: gap, calendar: calendar)
        let longest = longestStreak(from: unique, calendar: calendar)
        return Snapshot(
            count: count,
            longestStreak: longest,
            completedDays: days,
            completedToday: completedToday,
            isInGracePeriod: !completedToday && gap == 2 && count > 0
        )
    }

    static func currentCount(
        stored: String? = nil,
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Int {
        let days = storedDays(from: stored, defaults: defaults, calendar: calendar)
        return currentCount(from: days, now: now, calendar: calendar)
    }

    static func currentCount(from days: [Date], now: Date = .now, calendar: Calendar = .current) -> Int {
        let unique = Set(days.map { calendar.startOfDay(for: $0) })
        let today = calendar.startOfDay(for: now)
        guard let latest = unique.max() else { return 0 }
        let gap = calendar.dateComponents([.day], from: latest, to: today).day ?? .max
        return currentCount(from: unique, gap: gap, calendar: calendar)
    }

    private static func currentCount(from unique: Set<Date>, gap: Int, calendar: Calendar) -> Int {
        guard gap <= 2, let latest = unique.max() else { return 0 }

        var count = 0
        var missedPreviousDay = false
        var cursor = latest
        while true {
            if unique.contains(cursor) {
                count += 1
                missedPreviousDay = false
            } else if !missedPreviousDay {
                missedPreviousDay = true
            } else {
                break
            }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = calendar.startOfDay(for: previous)
        }
        return count
    }

    static func longestStreak(from days: [Date], calendar: Calendar = .current) -> Int {
        let unique = Set(days.map { calendar.startOfDay(for: $0) })
        return longestStreak(from: unique, calendar: calendar)
    }

    private static func longestStreak(from unique: Set<Date>, calendar: Calendar) -> Int {
        guard !unique.isEmpty else { return 0 }
        let sorted = unique.sorted()
        var best = 1
        var run = 1
        for index in 1..<sorted.count {
            let gap = calendar.dateComponents([.day], from: sorted[index - 1], to: sorted[index]).day ?? .max
            if gap <= 2 {
                run += 1
                best = max(best, run)
            } else {
                run = 1
            }
        }
        return best
    }

    static func storedDays(
        from stored: String? = nil,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) -> [Date] {
        let payload = stored ?? defaults.string(forKey: completionDaysKey) ?? ""
        guard !payload.isEmpty else { return [] }
        return payload.split(separator: ",").compactMap { token in
            date(fromDayKey: String(token), calendar: calendar)
        }
    }

    private static func save(_ days: [Date], in defaults: UserDefaults) {
        let keys = days
            .map { dayKey(for: $0) }
            .sorted()
        defaults.set(keys.joined(separator: ","), forKey: completionDaysKey)
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func date(fromDayKey key: String, calendar: Calendar) -> Date? {
        let pieces = key.split(separator: "-").compactMap { Int($0) }
        guard pieces.count == 3 else { return nil }
        var components = DateComponents()
        components.year = pieces[0]
        components.month = pieces[1]
        components.day = pieces[2]
        return calendar.date(from: components).map { calendar.startOfDay(for: $0) }
    }
}
