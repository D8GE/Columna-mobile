import UserNotifications
import XCTest
@testable import Columna

final class DailyReadingNotificationTests: XCTestCase {
    private var mockCenter: MockDailyReadingNotificationCenter!
    private var defaults: UserDefaults!
    private var calendar: Calendar!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        mockCenter = MockDailyReadingNotificationCenter()
        DailyReadingNotification.center = mockCenter
        suiteName = "DailyReadingNotificationTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    }

    override func tearDown() {
        DailyReadingNotification.resetCenter()
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        mockCenter = nil
        calendar = nil
        suiteName = nil
        super.tearDown()
    }

    func testRemovePendingAndDeliveredClearsBoth() {
        let ids = ["a", "b"]
        DailyReadingNotification.removePendingAndDelivered(identifiers: ids)
        XCTAssertEqual(mockCenter.removedPending, [ids])
        XCTAssertEqual(mockCenter.removedDelivered, [ids])
    }

    func testClearTodayTargetsTodayAndLegacyIdentifiersOnly() {
        let now = date(2026, 3, 15, 10, 0)
        let today = DailyReadingNotification.identifier(for: now, calendar: calendar)
        let tomorrowDay = calendar.date(byAdding: .day, value: 1, to: now)!
        let tomorrow = DailyReadingNotification.identifier(for: tomorrowDay, calendar: calendar)

        DailyReadingNotification.clearToday(now: now, calendar: calendar)

        XCTAssertEqual(mockCenter.removedPending, [[today, DailyReadingNotification.identifier]])
        XCTAssertEqual(mockCenter.removedDelivered, [[today, DailyReadingNotification.identifier]])
        XCTAssertFalse(mockCenter.removedPending.flatMap { $0 }.contains(tomorrow))
    }

    func testScheduleSkipsTodayWhenCompleteAndKeepsTomorrow() async {
        let now = date(2026, 3, 15, 8, 0)
        let reminderMinutes = 9 * 60
        defaults.set(reminderMinutes, forKey: DailyReadingNotification.minutesKey)
        defaults.set(
            ReadingStreak.dayKey(for: now, calendar: calendar),
            forKey: ReadingStreak.completionDaysKey
        )

        await DailyReadingNotification.schedule(
            minutes: reminderMinutes,
            now: now,
            calendar: calendar,
            defaults: defaults
        )

        let today = DailyReadingNotification.identifier(for: now, calendar: calendar)
        let tomorrowDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let tomorrow = DailyReadingNotification.identifier(for: tomorrowDay, calendar: calendar)

        XCTAssertFalse(mockCenter.pendingIdentifiers.contains(today))
        XCTAssertTrue(mockCenter.pendingIdentifiers.contains(tomorrow))
        XCTAssertFalse(mockCenter.pendingIdentifiers.contains(DailyReadingNotification.identifier))
    }

    func testHandleCompletionClearsTodayDeliveredAndPendingWhileTomorrowRemains() async {
        let now = date(2026, 3, 15, 8, 0)
        let reminderMinutes = 9 * 60
        defaults.set(reminderMinutes, forKey: DailyReadingNotification.minutesKey)

        await DailyReadingNotification.schedule(
            minutes: reminderMinutes,
            now: now,
            calendar: calendar,
            defaults: defaults
        )

        let today = DailyReadingNotification.identifier(for: now, calendar: calendar)
        let tomorrowDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let tomorrow = DailyReadingNotification.identifier(for: tomorrowDay, calendar: calendar)
        XCTAssertTrue(mockCenter.pendingIdentifiers.contains(today))
        XCTAssertTrue(mockCenter.pendingIdentifiers.contains(tomorrow))

        // Mark complete in defaults first so reschedule skips today.
        defaults.set(
            ReadingStreak.dayKey(for: now, calendar: calendar),
            forKey: ReadingStreak.completionDaysKey
        )
        mockCenter.resetTrackingOnly()

        await DailyReadingNotification.handleCompletion(
            now: now,
            calendar: calendar,
            defaults: defaults
        )

        XCTAssertTrue(
            mockCenter.removedPending.contains { $0.contains(today) },
            "completion should remove today's pending id"
        )
        XCTAssertTrue(
            mockCenter.removedDelivered.contains { $0.contains(today) },
            "completion should remove today's delivered banner id"
        )
        XCTAssertFalse(mockCenter.pendingIdentifiers.contains(today))
        XCTAssertTrue(mockCenter.pendingIdentifiers.contains(tomorrow))
    }

    func testDatedReminderIdentifiersOpenTheNextSitting() {
        let id = DailyReadingNotification.identifier(for: date(2026, 3, 15, 9, 0), calendar: calendar)
        XCTAssertTrue(DailyReadingNotification.isDailyReminderIdentifier(id))
        XCTAssertTrue(
            ReadingLaunch.requestsStart(
                identifier: id,
                userInfo: [:],
                actionIdentifier: UNNotificationDefaultActionIdentifier
            )
        )
    }

    func testTimeRescheduleRebuildsDatedWindow() async {
        let now = date(2026, 3, 15, 8, 0)
        await DailyReadingNotification.schedule(
            minutes: 9 * 60,
            now: now,
            calendar: calendar,
            defaults: defaults
        )
        let firstTomorrow = mockCenter.added.map(\.identifier)

        await DailyReadingNotification.schedule(
            minutes: 18 * 60,
            now: now,
            calendar: calendar,
            defaults: defaults
        )

        let today = DailyReadingNotification.identifier(for: now, calendar: calendar)
        XCTAssertTrue(mockCenter.pendingIdentifiers.contains(today))
        XCTAssertNotEqual(Set(firstTomorrow), [])
        // Legacy repeating id must never be re-added.
        XCTAssertFalse(mockCenter.pendingIdentifiers.contains(DailyReadingNotification.identifier))
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        var components = DateComponents()
        components.year = y
        components.month = m
        components.day = d
        components.hour = h
        components.minute = min
        components.second = 0
        return calendar.date(from: components)!
    }
}

private final class MockDailyReadingNotificationCenter: DailyReadingNotificationCenter {
    var removedPending: [[String]] = []
    var removedDelivered: [[String]] = []
    private(set) var added: [UNNotificationRequest] = []

    var pendingIdentifiers: Set<String> {
        Set(added.map(\.identifier))
    }

    func reset() {
        removedPending = []
        removedDelivered = []
        added = []
    }

    func resetTrackingOnly() {
        removedPending = []
        removedDelivered = []
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        removedPending.append(identifiers)
        let set = Set(identifiers)
        added.removeAll { set.contains($0.identifier) }
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
        removedDelivered.append(identifiers)
    }

    func add(_ request: UNNotificationRequest) async throws {
        added.removeAll { $0.identifier == request.identifier }
        added.append(request)
    }
}
