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
    /// Highest consecutive curriculum day the reader has finished. 0 means none.
    static let completedDayKey = "completedCurriculumDay"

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

    static func completedDay(in defaults: UserDefaults = .standard) -> Int {
        migrateCompletedDayIfNeeded(in: defaults)
        return defaults.integer(forKey: completedDayKey)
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
        let current = defaults.integer(forKey: completedDayKey)
        guard day == current + 1, day <= totalDays else { return }
        defaults.set(day, forKey: completedDayKey)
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
    }

    /// Existing installs used the calendar as the path frontier. Seed consecutive
    /// completions so “today” stays put; new journeys start at 0.
    private static func migrateCompletedDayIfNeeded(in defaults: UserDefaults = .standard) {
        if defaults.object(forKey: completedDayKey) != nil { return }
        guard defaults.object(forKey: startDateKey) != nil else {
            defaults.set(0, forKey: completedDayKey)
            return
        }
        let calendarDay = calendarDayNumber(
            startDate: startDate(in: defaults),
            totalDays: CatechismCatalog.days.count
        )
        defaults.set(max(0, calendarDay - 1), forKey: completedDayKey)
    }
}
