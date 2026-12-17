import Foundation
import WidgetKit

enum WidgetSync {
    static func currentSnapshot(
        in defaults: UserDefaults = .standard,
        now: Date = .now
    ) -> ColumnaWidgetSnapshot {
        let completionDaysRaw = defaults.string(forKey: ReadingStreak.completionDaysKey) ?? ""
        let text = ReadingCourse.storedText(in: defaults)
        let completedDay = text == .bible
            ? BibleCourse.completedDay(in: defaults)
            : JourneyProgress.completedDay(in: defaults)
        let catalog = ReadingCourse.days(for: text)
        let path = JourneyDay.visiblePath(completedDay: completedDay, catalog: catalog)
        let targetDay = path.first(where: \.isCurrent) ?? path.last(where: \.isCompleted)

        return ColumnaWidgetSnapshot(
            completionDaysRaw: completionDaysRaw,
            todayReadingTitle: targetDay?.title ?? "Today's sitting",
            courseTitle: text.title,
            dayNumber: targetDay?.number ?? 0,
            updatedAt: now
        )
    }

    static func sync(
        from defaults: UserDefaults = .standard,
        to widgetDefaults: UserDefaults? = ColumnaWidgetStore.sharedDefaults,
        reloadTimelines: Bool = true,
        now: Date = .now
    ) {
        let snapshot = currentSnapshot(in: defaults, now: now)
        ColumnaWidgetStore.save(snapshot, to: widgetDefaults)
        if reloadTimelines {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
