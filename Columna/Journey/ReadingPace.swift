import Foundation

struct ReadingPaceSnapshot: Equatable {
    var durations: [TimeInterval]
    var completedSittings: Int
    var remainingSittings: Int
    var startedAt: Date?
    var containerKind: String
}

enum ReadingPace {
    static let durationsKey = "readingSittingDurations"
    static let containerStartsKey = "readingContainerStartedAt"

    static func catechismSittingID(_ canonicalDay: Int) -> String {
        "catechism:\(canonicalDay)"
    }

    static func catechismContainerID(_ partName: String) -> String {
        "catechism:\(partName)"
    }

    static func bibleSittingID(_ day: Int) -> String {
        "bible:\(day)"
    }

    static func bibleSittingID(page: String, from: Int, to: Int) -> String {
        "bible:\(page):\(from)-\(to)"
    }

    static func bibleContainerID(_ bookID: String) -> String {
        "bible:\(bookID)"
    }

    static func record(
        sittingID: String,
        containerID: String,
        duration: TimeInterval,
        isFirstInContainer: Bool,
        now: Date = .now,
        defaults: UserDefaults = .standard
    ) {
        let seconds = duration.rounded()
        guard seconds >= 1 else { return }
        var durations = loadDurations(defaults)
        durations[sittingID] = seconds
        defaults.set(durations, forKey: durationsKey)

        var starts = loadStarts(defaults)
        if starts[containerID] == nil, isFirstInContainer {
            starts[containerID] = now.timeIntervalSince1970
            defaults.set(starts, forKey: containerStartsKey)
        }
    }

    static func duration(for sittingID: String, defaults: UserDefaults = .standard) -> TimeInterval? {
        loadDurations(defaults)[sittingID]
    }

    static func startedAt(containerID: String, defaults: UserDefaults = .standard) -> Date? {
        guard let stamp = loadStarts(defaults)[containerID] else { return nil }
        return Date(timeIntervalSince1970: stamp)
    }

    static func reset(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: durationsKey)
        defaults.removeObject(forKey: containerStartsKey)
    }

    static func snapshot(
        sittingIDs: [String],
        containerID: String,
        remainingSittings: Int,
        containerKind: String,
        defaults: UserDefaults = .standard
    ) -> ReadingPaceSnapshot {
        let durations = sittingIDs.compactMap { duration(for: $0, defaults: defaults) }
        let fullHistory = !sittingIDs.isEmpty && durations.count == sittingIDs.count
        return ReadingPaceSnapshot(
            durations: durations,
            completedSittings: sittingIDs.count,
            remainingSittings: remainingSittings,
            startedAt: fullHistory ? startedAt(containerID: containerID, defaults: defaults) : nil,
            containerKind: containerKind
        )
    }

    private static func loadDurations(_ defaults: UserDefaults) -> [String: Double] {
        defaults.dictionary(forKey: durationsKey) as? [String: Double] ?? [:]
    }

    private static func loadStarts(_ defaults: UserDefaults) -> [String: Double] {
        defaults.dictionary(forKey: containerStartsKey) as? [String: Double] ?? [:]
    }
}

struct ReadingInsight: Equatable, Identifiable {
    let id: String
    let symbol: String
    let eyebrow: String
    let value: String
    let accessibilityLabel: String

    static func choose(
        for snapshot: ReadingPaceSnapshot,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> ReadingInsight? {
        options(for: snapshot, now: now, calendar: calendar).randomElement()
    }

    static func options(
        for snapshot: ReadingPaceSnapshot,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [ReadingInsight] {
        let kind = snapshot.containerKind
        var options: [ReadingInsight] = []

        if snapshot.completedSittings > 0,
           snapshot.durations.count == snapshot.completedSittings,
           let spent = formattedDuration(snapshot.durations.reduce(0, +)) {
            options.append(ReadingInsight(
                id: "spent",
                symbol: "clock.fill",
                eyebrow: "So far",
                value: spent,
                accessibilityLabel: "You've spent \(spent) reading this \(kind) so far"
            ))
        }

        if snapshot.remainingSittings > 0, !snapshot.durations.isEmpty {
            let average = snapshot.durations.reduce(0, +) / Double(snapshot.durations.count)
            let remaining = average * Double(snapshot.remainingSittings)
            if let left = formattedDuration(remaining) {
                options.append(ReadingInsight(
                    id: "left",
                    symbol: "hourglass",
                    eyebrow: "Still ahead",
                    value: "About \(left)",
                    accessibilityLabel: "You have about \(left) left to finish this \(kind)"
                ))
            }
        }

        if snapshot.remainingSittings > 0,
           let finish = calendar.date(byAdding: .day, value: snapshot.remainingSittings, to: calendar.startOfDay(for: now)) {
            let sameYear = calendar.component(.year, from: finish) == calendar.component(.year, from: now)
            let valueStyle = sameYear
                ? Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.wide).day()
                : Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.wide).day().year()
            let spokenStyle = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
                .weekday(.wide)
                .month(.wide)
                .day()
                .year()
            let value = finish.formatted(valueStyle)
            let spoken = finish.formatted(spokenStyle)
            options.append(ReadingInsight(
                id: "finish",
                symbol: "calendar",
                eyebrow: "You'll finish",
                value: value,
                accessibilityLabel: "You'll finish this \(kind) on \(spoken)"
            ))
        }

        if snapshot.durations.count >= 2 {
            let average = snapshot.durations.reduce(0, +) / Double(snapshot.durations.count)
            if let typical = formattedDuration(average) {
                options.append(ReadingInsight(
                    id: "typical",
                    symbol: "timer",
                    eyebrow: "Each sitting",
                    value: "About \(typical)",
                    accessibilityLabel: "A sitting in this \(kind) usually takes about \(typical)"
                ))
            }
        }

        if let startedAt = snapshot.startedAt {
            let start = calendar.startOfDay(for: startedAt)
            let today = calendar.startOfDay(for: now)
            let days = max(1, (calendar.dateComponents([.day], from: start, to: today).day ?? 0) + 1)
            let value = days == 1 ? "1 day" : "\(days) days"
            options.append(ReadingInsight(
                id: "days",
                symbol: "sun.horizon.fill",
                eyebrow: "Days reading",
                value: value,
                accessibilityLabel: "You've been reading this \(kind) for \(value)"
            ))
        }

        return options
    }

    static func formattedDuration(_ interval: TimeInterval) -> String? {
        let seconds = Int(interval.rounded())
        guard seconds >= 1 else { return nil }
        if seconds < 60 {
            return "\(seconds) \(seconds == 1 ? "second" : "seconds")"
        }

        var hours = seconds / 3600
        var minutes = (seconds % 3600) / 60
        if seconds % 60 >= 30 {
            minutes += 1
        }
        if minutes == 60 {
            hours += 1
            minutes = 0
        }
        if hours > 0, minutes == 0 {
            return "\(hours) \(hours == 1 ? "hour" : "hours")"
        }
        if hours > 0 {
            return "\(hours) \(hours == 1 ? "hour" : "hours") \(minutes) \(minutes == 1 ? "minute" : "minutes")"
        }
        let shown = max(minutes, 1)
        return "\(shown) \(shown == 1 ? "minute" : "minutes")"
    }
}
