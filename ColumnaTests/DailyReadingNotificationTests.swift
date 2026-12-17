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

    func testStreakNightScheduleCreatesDatedHorizonWithPerDayStateAfterCompletingToday() async {
        // 5-day streak ending Monday March 16 (March 12..16).
        let keys = (12...16).map { day in
            ReadingStreak.dayKey(for: date(2026, 3, day, 12, 0), calendar: calendar)
        }
        defaults.set(keys.joined(separator: ","), forKey: ReadingStreak.completionDaysKey)

        let mondayMorning = date(2026, 3, 16, 9, 0)
        await StreakNightNotification.schedule(
            now: mondayMorning,
            calendar: calendar,
            defaults: defaults
        )

        let mondayID = StreakNightNotification.identifier(for: date(2026, 3, 16, 12, 0), calendar: calendar)
        let tuesdayID = StreakNightNotification.identifier(for: date(2026, 3, 17, 12, 0), calendar: calendar)
        let wednesdayID = StreakNightNotification.identifier(for: date(2026, 3, 18, 12, 0), calendar: calendar)
        let thursdayID = StreakNightNotification.identifier(for: date(2026, 3, 19, 12, 0), calendar: calendar)

        // Legacy single id is never re-added and Monday is skipped since it's complete.
        XCTAssertNil(mockCenter.request(withIdentifier: StreakNightNotification.identifier))
        XCTAssertNil(mockCenter.request(withIdentifier: mondayID))

        // Tuesday 10 PM: 1-day gap -> normal 5-day streak copy.
        let tuesday = mockCenter.request(withIdentifier: tuesdayID)
        XCTAssertEqual(tuesday?.content.title, "The flame is waiting")
        XCTAssertTrue(tuesday?.content.body.contains("5-day streak") == true)

        // Wednesday 10 PM: 2-day gap -> grace-period copy with 5-day count.
        let wednesday = mockCenter.request(withIdentifier: wednesdayID)
        XCTAssertEqual(wednesday?.content.title, "Keep the flame lit")
        XCTAssertTrue(wednesday?.content.body.contains("5-day flame") == true)

        // Thursday 10 PM: 3-day gap -> streak broken, generic copy with no count.
        let thursday = mockCenter.request(withIdentifier: thursdayID)
        XCTAssertEqual(thursday?.content.title, "The flame is waiting")
        XCTAssertFalse(thursday?.content.body.contains("5-day") == true)
    }

    func testStreakNightSchedulePastTenPMReflectsGraceDayTomorrowAndBreakAfter() async {
        // 4-day streak ending Sunday March 15; it is now Monday March 16 at 22:30 (not completed).
        let keys = (12...15).map { day in
            ReadingStreak.dayKey(for: date(2026, 3, day, 12, 0), calendar: calendar)
        }
        defaults.set(keys.joined(separator: ","), forKey: ReadingStreak.completionDaysKey)

        let mondayLate = date(2026, 3, 16, 22, 30)
        await StreakNightNotification.schedule(
            now: mondayLate,
            calendar: calendar,
            defaults: defaults
        )

        let mondayID = StreakNightNotification.identifier(for: date(2026, 3, 16, 12, 0), calendar: calendar)
        let tuesdayID = StreakNightNotification.identifier(for: date(2026, 3, 17, 12, 0), calendar: calendar)
        let wednesdayID = StreakNightNotification.identifier(for: date(2026, 3, 18, 12, 0), calendar: calendar)

        XCTAssertNil(mockCenter.request(withIdentifier: mondayID))

        let tuesday = mockCenter.request(withIdentifier: tuesdayID)
        XCTAssertEqual(tuesday?.content.title, "Keep the flame lit")
        XCTAssertTrue(tuesday?.content.body.contains("4-day flame") == true)

        let wednesday = mockCenter.request(withIdentifier: wednesdayID)
        XCTAssertEqual(wednesday?.content.title, "The flame is waiting")
        XCTAssertFalse(wednesday?.content.body.contains("4-day") == true)
    }

    func testHandleCompletionClearsTodayStreakNightAndUpdatesFutureCounts() async {
        // 3-day streak ending Sunday March 15; schedule on Monday morning before completing.
        let priorKeys = (13...15).map { day in
            ReadingStreak.dayKey(for: date(2026, 3, day, 12, 0), calendar: calendar)
        }
        defaults.set(priorKeys.joined(separator: ","), forKey: ReadingStreak.completionDaysKey)

        let mondayMorning = date(2026, 3, 16, 9, 0)
        await DailyReadingNotification.schedule(
            minutes: 9 * 60,
            now: mondayMorning,
            calendar: calendar,
            defaults: defaults
        )

        let mondayStreakID = StreakNightNotification.identifier(for: mondayMorning, calendar: calendar)
        let tuesdayStreakID = StreakNightNotification.identifier(
            for: date(2026, 3, 17, 12, 0),
            calendar: calendar
        )
        let wednesdayStreakID = StreakNightNotification.identifier(
            for: date(2026, 3, 18, 12, 0),
            calendar: calendar
        )

        // Before completing Monday: Monday 10 PM is scheduled (3-day), Tuesday 10 PM is grace (3-day).
        XCTAssertTrue(mockCenter.request(withIdentifier: mondayStreakID)?.content.body.contains("3-day streak") == true)
        XCTAssertEqual(mockCenter.request(withIdentifier: tuesdayStreakID)?.content.title, "Keep the flame lit")

        // Complete Monday -> 4-day streak.
        let updatedKeys = (13...16).map { day in
            ReadingStreak.dayKey(for: date(2026, 3, day, 12, 0), calendar: calendar)
        }
        defaults.set(updatedKeys.joined(separator: ","), forKey: ReadingStreak.completionDaysKey)
        mockCenter.resetTrackingOnly()

        await DailyReadingNotification.handleCompletion(
            now: mondayMorning,
            calendar: calendar,
            defaults: defaults
        )

        XCTAssertTrue(mockCenter.removedPending.contains { $0.contains(mondayStreakID) })
        XCTAssertTrue(mockCenter.removedDelivered.contains { $0.contains(mondayStreakID) })
        XCTAssertNil(mockCenter.request(withIdentifier: mondayStreakID))

        // Tuesday is now normal 4-day streak; Wednesday is grace 4-day flame.
        let tuesday = mockCenter.request(withIdentifier: tuesdayStreakID)
        XCTAssertEqual(tuesday?.content.title, "The flame is waiting")
        XCTAssertTrue(tuesday?.content.body.contains("4-day streak") == true)

        let wednesday = mockCenter.request(withIdentifier: wednesdayStreakID)
        XCTAssertEqual(wednesday?.content.title, "Keep the flame lit")
        XCTAssertTrue(wednesday?.content.body.contains("4-day flame") == true)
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
