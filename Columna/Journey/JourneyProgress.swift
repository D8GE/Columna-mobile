//
//  JourneyProgress.swift
//  Columna
//

import Foundation

/// The moment of day a reader commits to during onboarding. Choosing one
/// also seeds the daily reminder hour, which they can still edit.
enum ReadingMoment: String, CaseIterable, Identifiable {
    case morning
    case midday
    case evening
    case whenever

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: "Morning"
        case .midday: "Midday"
        case .evening: "Evening"
        case .whenever: "Whenever it fits"
        }
    }

    var detail: String {
        switch self {
        case .morning: "Before the day gets loud."
        case .midday: "A pause in the middle."
        case .evening: "As the day closes."
        case .whenever: "No fixed hour."
        }
    }

    var symbol: String {
        switch self {
        case .morning: "sunrise.fill"
        case .midday: "sun.max.fill"
        case .evening: "moon.stars.fill"
        case .whenever: "sparkles"
        }
    }

    /// Minutes from midnight for the reminder this option implies.
    var defaultReminderMinutes: Int {
        switch self {
        case .morning: 7 * 60
        case .midday: 12 * 60
        case .evening: 20 * 60
        case .whenever: 9 * 60
        }
    }
}

enum JourneyProgress {
    static let onboardingKey = "hasSeenOnboarding"
    static let startDateKey = "journeyStartDate"
    static let readingMomentKey = "readingMoment"
    /// Longest consecutive prefix of the *current* path that is finished. 0 means none.
    static let completedDayKey = "completedCurriculumDay"
    /// Canonical sitting ids that have been marked complete, independent of path order.
    static let completedCanonicalDaysKey = "completedCanonicalDays"
    /// CCC part names that have already received the section-complete bonus.
    static let completedPartsKey = "completedJourneyParts"

    /// Local calendar days since the journey start, 1-based, capped to the curriculum.
    static func calendarDayNumber(
        startDate: Date,
        now: Date = .now,
        totalDays: Int,
        calendar: Calendar = .current
    ) -> Int {
        let from = calendar.startOfDay(for: startDate)
        let to = calendar.startOfDay(for: now)
        let elapsed = calendar.dateComponents([.day], from: from, to: to).day ?? 0
        return min(max(elapsed + 1, 1), max(totalDays, 1))
    }

    static func completedCanonicalDays(in defaults: UserDefaults = .standard) -> Set<Int> {
        migrateCompletedDayIfNeeded(in: defaults)
        return parseCanonicalDays(defaults.string(forKey: completedCanonicalDaysKey) ?? "")
    }

    static func completedDay(in defaults: UserDefaults = .standard) -> Int {
        migrateCompletedDayIfNeeded(in: defaults)
        let count = consecutiveCompletedCount(
            of: completedCanonicalDays(in: defaults),
            along: CatechismCatalog.days
        )
        if defaults.integer(forKey: completedDayKey) != count {
            defaults.set(count, forKey: completedDayKey)
        }
        return count
    }

    /// Next sitting on the path. Stays on the last day once the curriculum is finished.
    static func availableDayNumber(
        totalDays: Int,
        defaults: UserDefaults = .standard
    ) -> Int {
        let total = max(totalDays, 1)
        return min(completedDay(in: defaults) + 1, total)
    }

    /// Advances only when `day` is the next unfinished sitting, so readers can
    /// work ahead one lesson at a time without skipping unread days.
    static func recordDayCompletion(
        _ day: Int,
        totalDays: Int = CatechismCatalog.days.count,
        defaults: UserDefaults = .standard
    ) {
        migrateCompletedDayIfNeeded(in: defaults)
        let path = CatechismCatalog.days
        let total = min(totalDays, path.count)
        guard day >= 1, day <= total else { return }
        let done = completedCanonicalDays(in: defaults)
        let current = consecutiveCompletedCount(of: done, along: path)
        guard day == current + 1 else { return }
        recordSittingCompletion(path[day - 1].canonicalDay, defaults: defaults)
    }

    /// Marks a sitting complete without skipping unread Journey days. If this
    /// sitting is the next path node, the frontier advances; otherwise XP and
    /// streak still count and the path catches up when earlier days are done.
    static func recordSittingCompletion(
        _ canonicalDay: Int,
        defaults: UserDefaults = .standard
    ) {
        migrateCompletedDayIfNeeded(in: defaults)
        guard CatechismCatalog.curriculum.days.contains(where: { $0.canonicalDay == canonicalDay }) else {
            return
        }
        var done = completedCanonicalDays(in: defaults)
        done.insert(canonicalDay)
        saveCanonicalDays(done, in: defaults)
        let count = consecutiveCompletedCount(of: done, along: CatechismCatalog.days)
        defaults.set(count, forKey: completedDayKey)
    }

    /// Records a CCC part as celebrated. Returns false if the bonus was already given.
    @discardableResult
    static func recordPartCompletion(
        _ partName: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        var done = parsePartNames(defaults.string(forKey: completedPartsKey) ?? "")
        if done.contains(partName) { return false }
        done.insert(partName)
        defaults.set(done.sorted().joined(separator: "\u{1e}"), forKey: completedPartsKey)
        return true
    }

    static func startDate(in defaults: UserDefaults = .standard, now: Date = .now) -> Date {
        if defaults.object(forKey: startDateKey) == nil {
            defaults.set(now.timeIntervalSince1970, forKey: startDateKey)
            return now
        }
        return Date(timeIntervalSince1970: defaults.double(forKey: startDateKey))
    }

    static func markJourneyStartedIfNeeded(now: Date = .now) {
        _ = startDate(now: now)
        migrateCompletedDayIfNeeded()
    }

    /// Seeds consecutive completions for existing installs without starting a journey.
    static func prepareStoredProgress(in defaults: UserDefaults = .standard) {
        migrateCompletedDayIfNeeded(in: defaults)
    }

    static func resetStartDate(in defaults: UserDefaults = .standard, now: Date = .now) {
        defaults.set(now.timeIntervalSince1970, forKey: startDateKey)
        defaults.set(0, forKey: completedDayKey)
        defaults.set("", forKey: completedCanonicalDaysKey)
        defaults.set("", forKey: completedPartsKey)
    }

    /// Recompute the consecutive frontier after the path order changes.
    static func syncCompletedDayWithCurrentOrder(in defaults: UserDefaults = .standard) {
        _ = completedDay(in: defaults)
    }

    /// Existing installs used the calendar as the path frontier. Seed consecutive
    /// completions so “today” stays put; new journeys start at 0.
    private static func migrateCompletedDayIfNeeded(in defaults: UserDefaults = .standard) {
        if defaults.object(forKey: completedDayKey) == nil {
            guard defaults.object(forKey: startDateKey) != nil else {
                defaults.set(0, forKey: completedDayKey)
                seedCanonicalDaysIfNeeded(in: defaults, completedCount: 0)
                return
            }
            let calendarDay = calendarDayNumber(
                startDate: startDate(in: defaults),
                totalDays: CatechismCatalog.curriculum.days.count
            )
            defaults.set(max(0, calendarDay - 1), forKey: completedDayKey)
        }
        seedCanonicalDaysIfNeeded(
            in: defaults,
            completedCount: defaults.integer(forKey: completedDayKey)
        )
    }

    private static func seedCanonicalDaysIfNeeded(in defaults: UserDefaults, completedCount: Int) {
        if defaults.object(forKey: completedCanonicalDaysKey) != nil { return }
        let count = min(max(completedCount, 0), CatechismCatalog.curriculum.days.count)
        let seeded = Set(CatechismCatalog.curriculum.days.prefix(count).map(\.canonicalDay))
        saveCanonicalDays(seeded, in: defaults)
    }

    private static func consecutiveCompletedCount(
        of done: Set<Int>,
        along path: [CurriculumDay]
    ) -> Int {
        var count = 0
        for sitting in path {
            guard done.contains(sitting.canonicalDay) else { break }
            count += 1
        }
        return count
    }

    private static func parseCanonicalDays(_ raw: String) -> Set<Int> {
        Set(raw.split(separator: ",").compactMap { Int($0) })
    }

    private static func parsePartNames(_ raw: String) -> Set<String> {
        Set(raw.split(separator: "\u{1e}").map(String.init).filter { !$0.isEmpty })
    }

    private static func saveCanonicalDays(_ days: Set<Int>, in defaults: UserDefaults) {
        let raw = days.sorted().map(String.init).joined(separator: ",")
        defaults.set(raw, forKey: completedCanonicalDaysKey)
    }
}
