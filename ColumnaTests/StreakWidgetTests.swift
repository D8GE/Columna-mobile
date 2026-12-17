import XCTest
@testable import Columna

final class StreakWidgetTests: XCTestCase {
    private var calendar: Calendar!
    private var today: Date!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar = cal
        today = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!
    }

    private func day(offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: today))!
    }

    private func rawDays(_ offsets: [Int]) -> String {
        offsets
            .map { ReadingStreak.dayKey(for: day(offset: $0), calendar: calendar) }
            .joined(separator: ",")
    }

    func testLitStateWhenCompletedToday() {
        let snapshot = ColumnaWidgetSnapshot(
            completionDaysRaw: rawDays([-2, -1, 0]),
            todayReadingTitle: "I Believe in God",
            courseTitle: "Catechism",
            dayNumber: 4,
            updatedAt: today
        )

        let state = snapshot.resolvedState(at: today, calendar: calendar)
        XCTAssertEqual(state.count, 3)
        XCTAssertEqual(state.flameState, .lit)
        XCTAssertTrue(state.isExtendedToday)
        XCTAssertEqual(state.dayLabel, "CATECHISM · DAY 4")
    }

    func testWaitingStateWhenNotYetExtendedToday() {
        let snapshot = ColumnaWidgetSnapshot(
            completionDaysRaw: rawDays([-3, -2, -1]),
            todayReadingTitle: "The Creation",
            courseTitle: "Catechism",
            dayNumber: 5,
            updatedAt: today
        )

        let state = snapshot.resolvedState(at: today, calendar: calendar)
        XCTAssertEqual(state.count, 3)
        XCTAssertEqual(state.flameState, .waiting)
        XCTAssertFalse(state.isExtendedToday)
    }

    func testGraceStateWhenYesterdayWasMissed() {
        let snapshot = ColumnaWidgetSnapshot(
            completionDaysRaw: rawDays([-4, -2]),
            todayReadingTitle: "Genesis 1–3",
            courseTitle: "Bible",
            dayNumber: 1,
            updatedAt: today
        )

        let state = snapshot.resolvedState(at: today, calendar: calendar)
        XCTAssertEqual(state.count, 2)
        XCTAssertEqual(state.flameState, .grace)
        XCTAssertFalse(state.isExtendedToday)
        XCTAssertEqual(state.dayLabel, "BIBLE · DAY 1")
    }

    func testUnlitStateWhenTwoConsecutiveDaysMissed() {
        let snapshot = ColumnaWidgetSnapshot(
            completionDaysRaw: rawDays([-5, -4, -3]),
            todayReadingTitle: "I Believe in God",
            courseTitle: "Catechism",
            dayNumber: 1,
            updatedAt: today
        )

        let state = snapshot.resolvedState(at: today, calendar: calendar)
        XCTAssertEqual(state.count, 0)
        XCTAssertEqual(state.flameState, .unlit)
        XCTAssertFalse(state.isExtendedToday)
    }

    func testTimelineRolloverTransitionsAcrossMidnights() {
        let snapshot = ColumnaWidgetSnapshot(
            completionDaysRaw: rawDays([-1, 0]),
            todayReadingTitle: "I Believe in God",
            courseTitle: "Catechism",
            dayNumber: 3,
            updatedAt: today
        )

        let dates = ColumnaWidgetSnapshot.timelineDates(from: today, calendar: calendar)
        XCTAssertEqual(dates.count, 4)

        let states = dates.map { snapshot.resolvedState(at: $0, calendar: calendar) }
        XCTAssertEqual(states[0].flameState, .lit)
        XCTAssertEqual(states[0].count, 2)

        XCTAssertEqual(states[1].flameState, .waiting)
        XCTAssertEqual(states[1].count, 2)

        XCTAssertEqual(states[2].flameState, .grace)
        XCTAssertEqual(states[2].count, 2)

        XCTAssertEqual(states[3].flameState, .unlit)
        XCTAssertEqual(states[3].count, 0)
    }

    func testWidgetStoreRoundTrip() {
        let suiteName = "columna.tests.widget.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let snapshot = ColumnaWidgetSnapshot(
            completionDaysRaw: rawDays([-1, 0]),
            todayReadingTitle: "I Believe in God",
            courseTitle: "Catechism",
            dayNumber: 12,
            updatedAt: Date(timeIntervalSince1970: 1_750_000_000)
        )

        ColumnaWidgetStore.save(snapshot, to: defaults)
        let loaded = ColumnaWidgetStore.load(from: defaults)
        XCTAssertEqual(loaded, snapshot)
    }

    func testWidgetSyncBuildsSnapshotFromAppDefaults() {
        let suiteName = "columna.tests.app.\(UUID().uuidString)"
        let appDefaults = UserDefaults(suiteName: suiteName)!
        let widgetSuiteName = "columna.tests.widget.sync.\(UUID().uuidString)"
        let widgetDefaults = UserDefaults(suiteName: widgetSuiteName)!
        defer {
            appDefaults.removePersistentDomain(forName: suiteName)
            widgetDefaults.removePersistentDomain(forName: widgetSuiteName)
        }

        appDefaults.set(rawDays([0]), forKey: ReadingStreak.completionDaysKey)
        appDefaults.set(ReadingText.catechism.rawValue, forKey: ReadingText.storageKey)

        WidgetSync.sync(
            from: appDefaults,
            to: widgetDefaults,
            reloadTimelines: false,
            now: today
        )

        let loaded = ColumnaWidgetStore.load(from: widgetDefaults)
        XCTAssertNotNil(loaded)
        let resolved = loaded?.resolvedState(at: today, calendar: calendar)
        XCTAssertEqual(resolved?.count, 1)
        XCTAssertEqual(resolved?.flameState, .lit)
        XCTAssertEqual(resolved?.courseTitle, "Catechism")
        XCTAssertEqual(resolved?.dayNumber, 1)
        XCTAssertFalse(resolved?.todayReadingTitle.isEmpty ?? true)
    }
}
