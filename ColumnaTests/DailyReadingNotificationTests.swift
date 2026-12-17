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

    func testSchedulePreviewsSequentialCatechismSittings() async {
        let now = date(2026, 3, 15, 8, 0)
        defaults.set(ReadingText.catechism.rawValue, forKey: ReadingText.storageKey)
        // Complete Days 1-4 so Day 5 ("I. The Desire for God") is next.
        for day in 1...4 {
            JourneyProgress.recordDayCompletion(day, defaults: defaults)
        }

        await DailyReadingNotification.schedule(
            minutes: 9 * 60,
            now: now,
            calendar: calendar,
            defaults: defaults
        )

        let todayID = DailyReadingNotification.identifier(for: now, calendar: calendar)
        let tomorrowDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let tomorrowID = DailyReadingNotification.identifier(for: tomorrowDay, calendar: calendar)

        let todayRequest = mockCenter.request(withIdentifier: todayID)
        let tomorrowRequest = mockCenter.request(withIdentifier: tomorrowID)

        XCTAssertEqual(todayRequest?.content.body, "Day 5: The Desire for God")
        XCTAssertEqual(tomorrowRequest?.content.body, "Day 6: Ways of Coming to Know God")
    }

    func testSchedulePreviewsBiblePassagesOnBibleTrack() async {
        let now = date(2026, 3, 15, 8, 0)
        defaults.set(ReadingText.bible.rawValue, forKey: ReadingText.storageKey)
        BibleChaptersPerDay.set(3, in: defaults)

        await DailyReadingNotification.schedule(
            minutes: 9 * 60,
            now: now,
            calendar: calendar,
            defaults: defaults
        )

        let todayID = DailyReadingNotification.identifier(for: now, calendar: calendar)
        let tomorrowDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let tomorrowID = DailyReadingNotification.identifier(for: tomorrowDay, calendar: calendar)

        let todayBody = mockCenter.request(withIdentifier: todayID)?.content.body ?? ""
        let tomorrowBody = mockCenter.request(withIdentifier: tomorrowID)?.content.body ?? ""

        XCTAssertTrue(todayBody.contains("Genesis 1–3"), "Unexpected today body: \(todayBody)")
        XCTAssertTrue(tomorrowBody.contains("Genesis 4–6"), "Unexpected tomorrow body: \(tomorrowBody)")
        XCTAssertFalse(todayBody.contains("Catechism"))
        XCTAssertFalse(tomorrowBody.contains("Catechism"))
    }

    func testScheduleAdvancesSittingPreviewAfterCompletingToday() async {
        let now = date(2026, 3, 15, 8, 0)
        defaults.set(ReadingText.bible.rawValue, forKey: ReadingText.storageKey)
        BibleChaptersPerDay.set(3, in: defaults)
        BibleCourse.recordDayCompletion(1, defaults: defaults)
        defaults.set(
            ReadingStreak.dayKey(for: now, calendar: calendar),
            forKey: ReadingStreak.completionDaysKey
        )

        await DailyReadingNotification.schedule(
            minutes: 9 * 60,
            now: now,
            calendar: calendar,
            defaults: defaults
        )

        let todayID = DailyReadingNotification.identifier(for: now, calendar: calendar)
        let tomorrowDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let tomorrowID = DailyReadingNotification.identifier(for: tomorrowDay, calendar: calendar)

        XCTAssertNil(mockCenter.request(withIdentifier: todayID))
        let tomorrowBody = mockCenter.request(withIdentifier: tomorrowID)?.content.body ?? ""
        XCTAssertTrue(tomorrowBody.contains("Genesis 4–6"), "Unexpected tomorrow body: \(tomorrowBody)")
    }

    func testFormattedCatechismTitleHandlesRomanNumeralsAndInBrief() {
        let desire = CurriculumDay(
            day: 5,
            canonicalDay: 5,
            from: 27,
            to: 30,
            page: "p1s1c1",
            title: "I. The Desire for God",
            part: "Profession of Faith",
            paragraphCount: 4
        )
        XCTAssertEqual(DailyReadingNotification.formattedCatechismTitle(for: desire), "The Desire for God")

        let inBrief = CurriculumDay(
            day: 8,
            canonicalDay: 8,
            from: 44,
            to: 49,
            page: "p1s1c1",
            title: "IN BRIEF",
            part: "Profession of Faith",
            paragraphCount: 6
        )
        XCTAssertEqual(
            DailyReadingNotification.formattedCatechismTitle(for: inBrief),
            "Profession of Faith — In Brief"
        )
    }

    func testMakeContentFallbackRespectsReadingTrack() {
        let catechism = DailyReadingNotification.makeContent(for: nil, text: .catechism)
        let bible = DailyReadingNotification.makeContent(for: nil, text: .bible)

        XCTAssertTrue(catechism.body.contains("Catechism"))
        XCTAssertTrue(bible.body.contains("Scripture"))
        XCTAssertFalse(bible.body.contains("Catechism"))
    }

    func testStreakNightContentMentionsStreakAtThreeOrMoreDays() {
        let below = StreakNightNotification.makeContent(streakCount: 2, isInGracePeriod: false)
        XCTAssertFalse(below.body.contains("2-day"))
        XCTAssertEqual(below.title, "The flame is waiting")

        let atThreshold = StreakNightNotification.makeContent(streakCount: 3, isInGracePeriod: false)
        XCTAssertTrue(atThreshold.body.contains("3-day streak"))

        let longer = StreakNightNotification.makeContent(streakCount: 12, isInGracePeriod: false)
        XCTAssertTrue(longer.body.contains("12-day streak"))
    }

    func testStreakNightContentUsesGentlerGracePeriodCopy() {
        let graceLong = StreakNightNotification.makeContent(streakCount: 12, isInGracePeriod: true)
        XCTAssertEqual(graceLong.title, "Keep the flame lit")
        XCTAssertEqual(
            graceLong.body,
            "Yesterday slipped by — a quick sitting today keeps your 12-day flame lit."
        )

        let graceShort = StreakNightNotification.makeContent(streakCount: 2, isInGracePeriod: true)
        XCTAssertEqual(graceShort.title, "Keep the flame lit")
        XCTAssertEqual(
            graceShort.body,
            "Yesterday slipped by — a quick sitting today keeps your flame lit."
        )
    }

    func testStreakNightContentForFireDateReflectsGracePeriod() {
        // 12 consecutive days ending March 13; evaluating tonight (March 15 at 22:00) is in grace period.
        let keys = (2...13).map { day in
            ReadingStreak.dayKey(for: date(2026, 3, day, 12, 0), calendar: calendar)
        }
        defaults.set(keys.joined(separator: ","), forKey: ReadingStreak.completionDaysKey)

        let fire = date(2026, 3, 15, 22, 0)
        let content = StreakNightNotification.contentForFireDate(
            fire,
            calendar: calendar,
            defaults: defaults
        )

        XCTAssertEqual(content.title, "Keep the flame lit")
        XCTAssertTrue(content.body.contains("12-day flame"))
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

    func request(withIdentifier identifier: String) -> UNNotificationRequest? {
        added.first { $0.identifier == identifier }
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
