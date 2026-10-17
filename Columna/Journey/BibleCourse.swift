//
//  BibleCourse.swift
//  Columna
//
//  Progress for the Scripture course. It walks the same number of sittings
//  as the Catechism path until a Bible curriculum exists. Completing a
//  sitting here does not move the Catechism.
//

import Foundation

enum BibleCourse {
    static let completedDayKey = "bibleCompletedCurriculumDay"
    static let demoSource = URL(string: "columna://bible/demo")!

    static func completedDay(in defaults: UserDefaults = .standard) -> Int {
        let total = max(CatechismCatalog.days.count, 1)
        return min(max(defaults.integer(forKey: completedDayKey), 0), total)
    }

    /// Advances only when `day` is the next unfinished sitting on this course.
    static func recordDayCompletion(_ day: Int, defaults: UserDefaults = .standard) {
        let total = CatechismCatalog.days.count
        guard day >= 1, day <= total else { return }
        let current = completedDay(in: defaults)
        guard day == current + 1 else { return }
        defaults.set(day, forKey: completedDayKey)
    }

    static func isComplete(day: Int, defaults: UserDefaults = .standard) -> Bool {
        day >= 1 && day <= completedDay(in: defaults)
    }
}
