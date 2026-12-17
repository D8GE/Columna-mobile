import Foundation

enum ReadingMoment: String, CaseIterable, Identifiable {
    case morning
    case midday
    case evening

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: "Morning"
        case .midday: "Midday"
        case .evening: "Evening"
        }
    }

    var detail: String {
        switch self {
        case .morning: "Before the day gets loud."
        case .midday: "A pause in the middle."
        case .evening: "As the day closes."
        }
    }

    var symbol: String {
        switch self {
        case .morning: "sunrise.fill"
        case .midday: "sun.max.fill"
        case .evening: "moon.stars.fill"
        }
    }

    var defaultReminderMinutes: Int {
        switch self {
        case .morning: 7 * 60
        case .midday: 12 * 60
        case .evening: 20 * 60
        }
    }
}

enum JourneyProgress {
    static let onboardingKey = "hasSeenOnboarding"
    static let startDateKey = "journeyStartDate"
    static let readingMomentKey = "readingMoment"
    static let completedDayKey = "completedCurriculumDay"
    static let completedCanonicalDaysKey = "completedCanonicalDays"
    static let completedPartsKey = "completedJourneyParts"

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

    static func availableDayNumber(
        totalDays: Int,
        defaults: UserDefaults = .standard
    ) -> Int {
        let total = max(totalDays, 1)
        return min(completedDay(in: defaults) + 1, total)
    }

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
        if defaults === UserDefaults.standard {
            WidgetSync.sync(from: defaults)
        }
    }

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

    static func prepareStoredProgress(in defaults: UserDefaults = .standard) {
        migrateCompletedDayIfNeeded(in: defaults)
    }

    static func resetStartDate(in defaults: UserDefaults = .standard, now: Date = .now) {
        defaults.set(now.timeIntervalSince1970, forKey: startDateKey)
        defaults.set(0, forKey: completedDayKey)
        defaults.set("", forKey: completedCanonicalDaysKey)
        defaults.set("", forKey: completedPartsKey)
        if defaults === UserDefaults.standard {
            WidgetSync.sync(from: defaults)
        }
    }

    static func syncCompletedDayWithCurrentOrder(in defaults: UserDefaults = .standard) {
        _ = completedDay(in: defaults)
    }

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
