import Foundation

enum BibleCourse {
    static let completedDayKey = "bibleCompletedCurriculumDay"
    static let demoSource = URL(string: "columna://bible/demo")!

    static func sourceURL(forDay day: Int) -> URL {
        guard let sitting = BibleCatalog.day(day) else { return demoSource }
        let raw = "columna://bible/\(sitting.page)/\(sitting.from)-\(sitting.to)"
        return URL(string: raw) ?? demoSource
    }

    static func completedDay(in defaults: UserDefaults = .standard) -> Int {
        let total = max(BibleCatalog.days.count, 1)
        return min(max(defaults.integer(forKey: completedDayKey), 0), total)
    }

    static func recordDayCompletion(_ day: Int, defaults: UserDefaults = .standard) {
        let total = BibleCatalog.days.count
        guard day >= 1, day <= total else { return }
        let current = completedDay(in: defaults)
        guard day == current + 1 else { return }
        defaults.set(day, forKey: completedDayKey)
    }

    static func isComplete(day: Int, defaults: UserDefaults = .standard) -> Bool {
        day >= 1 && day <= completedDay(in: defaults)
    }
}
