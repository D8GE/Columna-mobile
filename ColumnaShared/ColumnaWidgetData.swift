import Foundation

enum ColumnaWidgetGroup {
    static let identifier = "group.epochdigital.Columna"
}

enum ColumnaWidgetDeepLink {
    static let scheme = "columna"
    static let startReadingHost = "start-reading"
    static let startReadingURL = URL(string: "\(scheme)://\(startReadingHost)")!
}

enum StreakFlameState: String, Codable, Equatable, Sendable {
    case lit
    case waiting
    case grace
    case unlit

    var isExtendedToday: Bool {
        self == .lit
    }

    /// Matches the in-app toolbar language: lit flame when extended today,
    /// muted/attention indicator when today's sitting hasn't been completed yet.
    var lockScreenSymbolName: String {
        switch self {
        case .lit:
            "flame.fill"
        case .waiting, .grace:
            "exclamationmark.circle.fill"
        case .unlit:
            "flame"
        }
    }

    var homeScreenSymbolName: String {
        switch self {
        case .lit:
            "flame.fill"
        case .waiting:
            "exclamationmark.circle.fill"
        case .grace:
            "flame.fill"
        case .unlit:
            "flame"
        }
    }

    var badgeText: String {
        switch self {
        case .lit:
            "LIT TODAY"
        case .waiting:
            "NOT EXTENDED"
        case .grace:
            "GRACE DAY"
        case .unlit:
            "START TODAY"
        }
    }

    var lockScreenSubtitle: String {
        switch self {
        case .lit:
            "Extended today"
        case .waiting:
            "Not extended"
        case .grace:
            "Grace day · Read today"
        case .unlit:
            "Not extended"
        }
    }
}

struct ColumnaWidgetState: Equatable, Sendable {
    let count: Int
    let flameState: StreakFlameState
    let todayReadingTitle: String
    let courseTitle: String
    let dayNumber: Int

    var isExtendedToday: Bool {
        flameState.isExtendedToday
    }

    var dayLabel: String {
        guard dayNumber > 0 else { return courseTitle.uppercased() }
        return "\(courseTitle.uppercased()) · DAY \(dayNumber)"
    }

    var accessibilitySummary: String {
        let streakPhrase: String
        if count == 0 {
            streakPhrase = "No active streak."
        } else {
            let unit = count == 1 ? "day" : "days"
            streakPhrase = "\(count) \(unit) streak."
        }
        let statePhrase: String
        switch flameState {
        case .lit:
            statePhrase = "Extended today."
        case .waiting:
            statePhrase = "Not extended today."
        case .grace:
            statePhrase = "Grace day, read today to keep your streak."
        case .unlit:
            statePhrase = "Finish a sitting to light the flame."
        }
        return "\(streakPhrase) \(statePhrase) Today's reading: \(todayReadingTitle)."
    }
}

struct ColumnaWidgetSitting: Codable, Equatable, Sendable {
    let dayNumber: Int
    let title: String
}

struct ColumnaWidgetSnapshot: Codable, Equatable, Sendable {
    let completionDaysRaw: String
    let todayReadingTitle: String
    let courseTitle: String
    let dayNumber: Int
    let updatedAt: Date
    let upcomingSittings: [ColumnaWidgetSitting]

    init(
        completionDaysRaw: String,
        todayReadingTitle: String,
        courseTitle: String,
        dayNumber: Int,
        updatedAt: Date,
        upcomingSittings: [ColumnaWidgetSitting] = []
    ) {
        self.completionDaysRaw = completionDaysRaw
        self.todayReadingTitle = todayReadingTitle
        self.courseTitle = courseTitle
        self.dayNumber = dayNumber
        self.updatedAt = updatedAt
        self.upcomingSittings = upcomingSittings
    }

    private enum CodingKeys: String, CodingKey {
        case completionDaysRaw
        case todayReadingTitle
        case courseTitle
        case dayNumber
        case updatedAt
        case upcomingSittings
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        completionDaysRaw = try container.decode(String.self, forKey: .completionDaysRaw)
        todayReadingTitle = try container.decode(String.self, forKey: .todayReadingTitle)
        courseTitle = try container.decode(String.self, forKey: .courseTitle)
        dayNumber = try container.decode(Int.self, forKey: .dayNumber)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        upcomingSittings = try container.decodeIfPresent([ColumnaWidgetSitting].self, forKey: .upcomingSittings) ?? []
    }

    static let placeholder = ColumnaWidgetSnapshot(
        completionDaysRaw: "",
        todayReadingTitle: "I Believe in God",
        courseTitle: "Catechism",
        dayNumber: 1,
        updatedAt: .now
    )

    func resolvedState(
        at now: Date = .now,
        calendar: Calendar = .current
    ) -> ColumnaWidgetState {
        let completionDays = Self.parseCompletionDays(from: completionDaysRaw, calendar: calendar)
        let computed = Self.computeStreak(from: completionDays, now: now, calendar: calendar)
        let flameState: StreakFlameState
        if computed.count == 0 {
            flameState = .unlit
        } else if computed.completedToday {
            flameState = .lit
        } else if computed.isInGracePeriod {
            flameState = .grace
        } else {
            flameState = .waiting
        }

        let startOfNow = calendar.startOfDay(for: now)
        let startOfUpdated = calendar.startOfDay(for: updatedAt)
        let rolledPastUpdatedDay = startOfNow > startOfUpdated
        let completedOnUpdatedDay = completionDays.contains(startOfUpdated)

        let resolvedTitle: String
        let resolvedDayNumber: Int
        if rolledPastUpdatedDay && completedOnUpdatedDay {
            if let nextSitting = upcomingSittings.first {
                resolvedTitle = nextSitting.title.isEmpty ? "Today's sitting" : nextSitting.title
                resolvedDayNumber = max(nextSitting.dayNumber, 0)
            } else {
                resolvedTitle = "Today's sitting"
                resolvedDayNumber = 0
            }
        } else {
            resolvedTitle = todayReadingTitle.isEmpty ? "Today's sitting" : todayReadingTitle
            resolvedDayNumber = max(dayNumber, 0)
        }

        return ColumnaWidgetState(
            count: computed.count,
            flameState: flameState,
            todayReadingTitle: resolvedTitle,
            courseTitle: courseTitle.isEmpty ? "Catechism" : courseTitle,
            dayNumber: resolvedDayNumber
        )
    }

    /// Generates timeline dates covering `now` and the next three midnight rollovers
    /// so the widget automatically transitions across lit -> waiting -> grace -> unlit.
    static func timelineDates(
        from now: Date = .now,
        calendar: Calendar = .current
    ) -> [Date] {
        let startOfToday = calendar.startOfDay(for: now)
        var dates = [now]
        for dayOffset in 1...3 {
            if let midnight = calendar.date(byAdding: .day, value: dayOffset, to: startOfToday) {
                dates.append(midnight)
            }
        }
        return dates
    }

    private struct ComputedStreak {
        let count: Int
        let completedToday: Bool
        let isInGracePeriod: Bool
    }

    private static func parseCompletionDays(
        from raw: String,
        calendar: Calendar
    ) -> Set<Date> {
        let days: [Date] = raw.split(separator: ",").compactMap { token in
            let pieces = token.split(separator: "-").compactMap { Int($0) }
            guard pieces.count == 3 else { return nil }
            var components = DateComponents()
            components.year = pieces[0]
            components.month = pieces[1]
            components.day = pieces[2]
            return calendar.date(from: components).map { calendar.startOfDay(for: $0) }
        }
        return Set(days)
    }

    /// Mirrors `ReadingStreak.snapshot(stored:now:calendar:)` so the widget extension
    /// stays exact across midnight boundaries without importing the full app target.
    private static func computeStreak(
        from unique: Set<Date>,
        now: Date,
        calendar: Calendar
    ) -> ComputedStreak {
        let today = calendar.startOfDay(for: now)
        guard let latest = unique.max() else {
            return ComputedStreak(count: 0, completedToday: false, isInGracePeriod: false)
        }
        let gap = calendar.dateComponents([.day], from: latest, to: today).day ?? .max
        let completedToday = unique.contains(today)
        guard gap <= 2 else {
            return ComputedStreak(count: 0, completedToday: false, isInGracePeriod: false)
        }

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

        return ComputedStreak(
            count: count,
            completedToday: completedToday,
            isInGracePeriod: !completedToday && gap == 2 && count > 0
        )
    }
}

enum ColumnaWidgetStore {
    static let snapshotKey = "columna.widget.streakSnapshot"

    static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: ColumnaWidgetGroup.identifier)
    }

    static func save(
        _ snapshot: ColumnaWidgetSnapshot,
        to defaults: UserDefaults? = sharedDefaults
    ) {
        guard let defaults,
              let data = try? JSONEncoder().encode(snapshot) else {
            return
        }
        defaults.set(data, forKey: snapshotKey)
    }

    static func load(from defaults: UserDefaults? = sharedDefaults) -> ColumnaWidgetSnapshot? {
        guard let defaults,
              let data = defaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(ColumnaWidgetSnapshot.self, from: data) else {
            return nil
        }
        return snapshot
    }
}
