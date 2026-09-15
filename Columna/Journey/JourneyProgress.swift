//
//  JourneyProgress.swift
//  Columna
//

import Foundation

enum JourneyProgress {
    static let onboardingKey = "hasSeenOnboarding"
    static let startDateKey = "journeyStartDate"

    /// Local calendar days since the journey start, 1-based, capped to the curriculum.
    static func currentDayNumber(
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

    static func startDate(in defaults: UserDefaults = .standard, now: Date = .now) -> Date {
        if defaults.object(forKey: startDateKey) == nil {
            defaults.set(now.timeIntervalSince1970, forKey: startDateKey)
            return now
        }
        return Date(timeIntervalSince1970: defaults.double(forKey: startDateKey))
    }

    static func markJourneyStartedIfNeeded(now: Date = .now) {
        _ = startDate(now: now)
    }

    static func resetStartDate(in defaults: UserDefaults = .standard, now: Date = .now) {
        defaults.set(now.timeIntervalSince1970, forKey: startDateKey)
    }
}
