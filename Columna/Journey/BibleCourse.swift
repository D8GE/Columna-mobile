import Foundation

enum BibleCourse {
    static let completedDayKey = "bibleCompletedCurriculumDay"
    static let frontierKey = "bibleReadingFrontier"
    static let demoSource = URL(string: "columna://bible/demo")!

    struct Frontier: Equatable {
        let bookID: String
        let chapter: Int

        var storageValue: String { "\(bookID):\(chapter)" }

        static func parse(_ raw: String) -> Frontier? {
            let parts = raw.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2,
                  let chapter = Int(parts[1]),
                  chapter >= 1 else {
                return nil
            }
            let bookID = String(parts[0])
            guard !bookID.isEmpty else { return nil }
            return Frontier(bookID: bookID, chapter: chapter)
        }
    }

    static func sourceURL(forDay day: Int) -> URL {
        guard let sitting = BibleCatalog.day(day) else { return demoSource }
        let raw = "columna://bible/\(sitting.page)/\(sitting.from)-\(sitting.to)"
        return URL(string: raw) ?? demoSource
    }

    static func completedDay(in defaults: UserDefaults = .standard) -> Int {
        syncCompletedDayWithCurrentPlan(in: defaults)
        let total = max(BibleCatalog.days(chaptersPerDay: BibleChaptersPerDay.current(in: defaults)).count, 1)
        return min(max(defaults.integer(forKey: completedDayKey), 0), total)
    }

    static func recordDayCompletion(_ day: Int, defaults: UserDefaults = .standard) {
        let plan = BibleCatalog.days(chaptersPerDay: BibleChaptersPerDay.current(in: defaults))
        guard day >= 1, day <= plan.count else { return }
        let current = completedDay(in: defaults)
        guard day == current + 1 else { return }
        let sitting = plan[day - 1]
        setFrontier(Frontier(bookID: sitting.page, chapter: sitting.to), in: defaults)
        defaults.set(day, forKey: completedDayKey)
        if defaults === UserDefaults.standard {
            WidgetSync.sync(from: defaults)
        }
    }

    static func isComplete(day: Int, defaults: UserDefaults = .standard) -> Bool {
        day >= 1 && day <= completedDay(in: defaults)
    }

    static func frontier(in defaults: UserDefaults = .standard) -> Frontier? {
        migrateIfNeeded(in: defaults)
        guard let raw = defaults.string(forKey: frontierKey) else { return nil }
        return Frontier.parse(raw)
    }

    static func setChaptersPerDay(_ value: Int, in defaults: UserDefaults = .standard) {
        migrateIfNeeded(in: defaults)
        let next = BibleChaptersPerDay.clamp(value)
        guard next != BibleChaptersPerDay.current(in: defaults) else {
            syncCompletedDayWithCurrentPlan(in: defaults)
            return
        }
        BibleChaptersPerDay.set(next, in: defaults)
        BibleCatalog.clearCache()
        syncCompletedDayWithCurrentPlan(in: defaults)
        if defaults === UserDefaults.standard {
            WidgetSync.sync(from: defaults)
        }
    }

    /// Recomputes the day index from the chapter frontier against the active plan.
    static func syncCompletedDayWithCurrentPlan(in defaults: UserDefaults = .standard) {
        migrateIfNeeded(in: defaults)
        let plan = BibleCatalog.days(chaptersPerDay: BibleChaptersPerDay.current(in: defaults))
        let storedFrontier: Frontier?
        if let raw = defaults.string(forKey: frontierKey) {
            storedFrontier = Frontier.parse(raw)
        } else {
            storedFrontier = nil
        }
        let count = completedSittingCount(frontier: storedFrontier, in: plan)
        if defaults.integer(forKey: completedDayKey) != count {
            defaults.set(count, forKey: completedDayKey)
        }
    }

    static func reset(in defaults: UserDefaults = .standard) {
        defaults.set(0, forKey: completedDayKey)
        defaults.removeObject(forKey: frontierKey)
        if defaults === UserDefaults.standard {
            WidgetSync.sync(from: defaults)
        }
    }

    static func migrateIfNeeded(in defaults: UserDefaults = .standard) {
        if defaults.object(forKey: frontierKey) != nil { return }

        let storedDay = max(defaults.integer(forKey: completedDayKey), 0)
        guard storedDay > 0 else {
            defaults.set("", forKey: frontierKey)
            defaults.set(0, forKey: completedDayKey)
            return
        }

        let legacy = BibleCatalog.bundledCurriculum.days
        if storedDay >= legacy.count, let last = legacy.last {
            setFrontier(Frontier(bookID: last.page, chapter: last.to), in: defaults)
        } else if storedDay <= legacy.count {
            let sitting = legacy[storedDay - 1]
            setFrontier(Frontier(bookID: sitting.page, chapter: sitting.to), in: defaults)
        } else {
            defaults.set("", forKey: frontierKey)
        }
        syncCompletedDayWithCurrentPlan(in: defaults)
    }

    private static func setFrontier(_ frontier: Frontier?, in defaults: UserDefaults) {
        if let frontier {
            defaults.set(frontier.storageValue, forKey: frontierKey)
        } else {
            defaults.set("", forKey: frontierKey)
        }
    }

    private static func completedSittingCount(
        frontier: Frontier?,
        in plan: [CurriculumDay]
    ) -> Int {
        guard let frontier else { return 0 }
        guard let frontierOrder = BibleText.book(id: frontier.bookID)?.order else { return 0 }

        var completed = 0
        for sitting in plan {
            guard let sittingOrder = BibleText.book(id: sitting.page)?.order else { break }
            if sittingOrder < frontierOrder
                || (sittingOrder == frontierOrder && sitting.to <= frontier.chapter) {
                completed += 1
            } else {
                break
            }
        }
        return completed
    }
}
