//
//  ReadingXP.swift
//  Columna
//
//  Completing a sitting awards 15 XP, plus 5 more for each earlier sitting
//  finished on the same local day (15, then 20, then 25, …). Finishing a
//  CCC part awards a flat 100 XP bonus.
//

import Foundation

enum ReadingXP {
    static let totalKey = "readingTotalXP"
    static let todayCountKey = "readingXPTodayCount"
    static let todayDayKey = "readingXPTodayDay"

    static let baseAmount = 15
    static let sameDayBonus = 5
    static let sectionBonus = 100

    /// XP for the next sitting today, given how many are already done today.
    static func amount(forCompletedCountToday completedToday: Int) -> Int {
        baseAmount + sameDayBonus * max(completedToday, 0)
    }

    /// Adds this sitting’s XP and returns the amount just earned.
    @discardableResult
    static func awardCompletion(
        now: Date = .now,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> Int {
        refreshTodayIfNeeded(now: now, calendar: calendar, defaults: defaults)
        let completedToday = defaults.integer(forKey: todayCountKey)
        let awarded = amount(forCompletedCountToday: completedToday)
        defaults.set(completedToday + 1, forKey: todayCountKey)
        defaults.set(defaults.integer(forKey: totalKey) + awarded, forKey: totalKey)
        return awarded
    }

    /// Flat bonus for finishing a CCC part. Safe to call once per part.
    @discardableResult
    static func awardSectionBonus(
        defaults: UserDefaults = .standard
    ) -> Int {
        defaults.set(defaults.integer(forKey: totalKey) + sectionBonus, forKey: totalKey)
        return sectionBonus
    }

    static func total(in defaults: UserDefaults = .standard) -> Int {
        defaults.integer(forKey: totalKey)
    }

    static func reset(in defaults: UserDefaults = .standard) {
        defaults.set(0, forKey: totalKey)
        defaults.set(0, forKey: todayCountKey)
        defaults.set("", forKey: todayDayKey)
    }

    private static func refreshTodayIfNeeded(
        now: Date,
        calendar: Calendar,
        defaults: UserDefaults
    ) {
        let todayKey = ReadingStreak.dayKey(for: now, calendar: calendar)
        if defaults.string(forKey: todayDayKey) == todayKey { return }
        defaults.set(todayKey, forKey: todayDayKey)
        defaults.set(0, forKey: todayCountKey)
    }
}
