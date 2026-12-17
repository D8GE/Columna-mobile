import Foundation
import WidgetKit

enum WidgetSync {
    private static let cachedUpcomingSittingCount = 3

    static func currentSnapshot(
        in defaults: UserDefaults = .standard,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> ColumnaWidgetSnapshot {
        let completionDaysRaw = defaults.string(forKey: ReadingStreak.completionDaysKey) ?? ""
        let completedToday = ReadingStreak.snapshot(
            stored: completionDaysRaw,
            now: now,
            calendar: calendar,
            defaults: defaults
        ).completedToday

        let upcoming = DailyReadingNotification.upcomingSittings(in: defaults)
        let days = upcoming.days
        let nextIndex = upcoming.nextIndex

        let todaySitting: CurriculumDay?
        if completedToday, nextIndex > 0, days.indices.contains(nextIndex - 1) {
            todaySitting = days[nextIndex - 1]
        } else if days.indices.contains(nextIndex) {
            todaySitting = days[nextIndex]
        } else {
            todaySitting = days.last
        }

        let upcomingSittings: [ColumnaWidgetSitting]
        if days.indices.contains(nextIndex) {
            let endIndex = min(nextIndex + cachedUpcomingSittingCount, days.count)
            upcomingSittings = days[nextIndex..<endIndex].map { sitting in
                ColumnaWidgetSitting(dayNumber: sitting.day, title: sitting.title)
            }
        } else {
            upcomingSittings = []
        }

        return ColumnaWidgetSnapshot(
            completionDaysRaw: completionDaysRaw,
            todayReadingTitle: todaySitting?.title ?? "Today's sitting",
            courseTitle: upcoming.text.title,
            dayNumber: todaySitting?.day ?? 0,
            updatedAt: now,
            upcomingSittings: upcomingSittings
        )
    }

    static func sync(
        from defaults: UserDefaults = .standard,
        to widgetDefaults: UserDefaults? = ColumnaWidgetStore.sharedDefaults,
        reloadTimelines: Bool = true,
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        let snapshot = currentSnapshot(in: defaults, now: now, calendar: calendar)
        ColumnaWidgetStore.save(snapshot, to: widgetDefaults)
        if reloadTimelines {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
