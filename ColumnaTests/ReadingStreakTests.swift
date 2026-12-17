import XCTest
@testable import Columna

final class ReadingStreakTests: XCTestCase {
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

    func testConsecutiveDaysCounted() {
        let days = (-4...0).map { day(offset: $0) }
        XCTAssertEqual(ReadingStreak.currentCount(from: days, now: today, calendar: calendar), 5)
    }

    func testSingleMissedDayPreservesStreak() {
        let days = [-5, -4, -3, -1, 0].map { day(offset: $0) }
        XCTAssertEqual(ReadingStreak.currentCount(from: days, now: today, calendar: calendar), 5)
    }

    func testMultipleNonConsecutiveMissedDaysPreserveStreak() {
        // 60 completed days with two non-consecutive missed days weeks apart.
        let missedOffsets: Set<Int> = [-10, -35]
        let days = (-61...0)
            .filter { !missedOffsets.contains($0) }
            .map { day(offset: $0) }

        XCTAssertEqual(days.count, 60)
        XCTAssertEqual(ReadingStreak.currentCount(from: days, now: today, calendar: calendar), 60)
    }

    func testAlternatingDaysNeverMissTwice() {
        let days = [-6, -4, -2, 0].map { day(offset: $0) }
        XCTAssertEqual(ReadingStreak.currentCount(from: days, now: today, calendar: calendar), 4)
    }

    func testTwoConsecutiveMissedDaysInPastBreakStreak() {
        // Missed offsets -3 and -4; earlier days (-5, -6, -7) should not be counted.
        let days = [-7, -6, -5, -2, -1, 0].map { day(offset: $0) }
        XCTAssertEqual(ReadingStreak.currentCount(from: days, now: today, calendar: calendar), 3)
    }

    func testTwoConsecutiveMissedDaysUpToTodayResetsToZero() {
        // Latest completion was 3 days ago (missed -2 and -1, plus not yet done today).
        let days = [-5, -4, -3].map { day(offset: $0) }
        XCTAssertEqual(ReadingStreak.currentCount(from: days, now: today, calendar: calendar), 0)
    }

    func testGracePeriodSnapshotWhenYesterdayWasMissed() {
        let stored = [-4, -2].map { ReadingStreak.dayKey(for: day(offset: $0), calendar: calendar) }
            .joined(separator: ",")
        let snapshot = ReadingStreak.snapshot(stored: stored, now: today, calendar: calendar)

        XCTAssertEqual(snapshot.count, 2)
        XCTAssertEqual(snapshot.longestStreak, 2)
        XCTAssertFalse(snapshot.completedToday)
        XCTAssertTrue(snapshot.isInGracePeriod)
        XCTAssertFalse(snapshot.isReturningAfterBreak)
    }

    func testLongestStreakAcrossBrokenStretches() {
        // First stretch: -12...-8 (5 days). Missed -7 and -6. Second stretch: -5, -3, -2 (3 days, single miss on -4).
        let days = [-12, -11, -10, -9, -8, -5, -3, -2].map { day(offset: $0) }
        XCTAssertEqual(ReadingStreak.longestStreak(from: days, calendar: calendar), 5)
    }

    func testLongestStreakEmptyIsZero() {
        XCTAssertEqual(ReadingStreak.longestStreak(from: [], calendar: calendar), 0)
    }

    func testReturningAfterBreakSnapshot() {
        let stored = [-10, -9, -8, -7, -4, -3]
            .map { ReadingStreak.dayKey(for: day(offset: $0), calendar: calendar) }
            .joined(separator: ",")
        let snapshot = ReadingStreak.snapshot(stored: stored, now: today, calendar: calendar)

        XCTAssertEqual(snapshot.count, 0)
        XCTAssertEqual(snapshot.longestStreak, 4)
        XCTAssertEqual(snapshot.completedDays.count, 6)
        XCTAssertFalse(snapshot.completedToday)
        XCTAssertFalse(snapshot.isInGracePeriod)
        XCTAssertTrue(snapshot.isReturningAfterBreak)
    }

    func testFreshUserSnapshotIsNotReturningAfterBreak() {
        let snapshot = ReadingStreak.snapshot(stored: "", now: today, calendar: calendar)

        XCTAssertEqual(snapshot.count, 0)
        XCTAssertEqual(snapshot.longestStreak, 0)
        XCTAssertTrue(snapshot.completedDays.isEmpty)
        XCTAssertFalse(snapshot.isReturningAfterBreak)
    }
}
