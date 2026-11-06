import XCTest
@testable import Columna

final class ReadingPaceTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "ReadingPaceTests")
        defaults.removePersistentDomain(forName: "ReadingPaceTests")
    }

    func testRecordKeepsTheFirstDayInASection() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        ReadingPace.record(
            sittingID: ReadingPace.catechismSittingID(1),
            containerID: ReadingPace.catechismContainerID("Prologue"),
            duration: 125,
            isFirstInContainer: true,
            now: start,
            defaults: defaults
        )
        ReadingPace.record(
            sittingID: ReadingPace.catechismSittingID(2),
            containerID: ReadingPace.catechismContainerID("Prologue"),
            duration: 240,
            isFirstInContainer: false,
            now: start.addingTimeInterval(86_400),
            defaults: defaults
        )

        XCTAssertEqual(ReadingPace.duration(for: ReadingPace.catechismSittingID(1), defaults: defaults), 125)
        XCTAssertEqual(ReadingPace.duration(for: ReadingPace.catechismSittingID(2), defaults: defaults), 240)
        XCTAssertEqual(
            ReadingPace.startedAt(containerID: ReadingPace.catechismContainerID("Prologue"), defaults: defaults),
            start
        )
    }

    func testLaterSectionDoesNotInventAStartDate() {
        ReadingPace.record(
            sittingID: ReadingPace.bibleSittingID(4),
            containerID: ReadingPace.bibleContainerID("GEN"),
            duration: 300,
            isFirstInContainer: false,
            defaults: defaults
        )
        XCTAssertNil(ReadingPace.startedAt(containerID: ReadingPace.bibleContainerID("GEN"), defaults: defaults))
    }

    func testResetClearsStoredPace() {
        ReadingPace.record(
            sittingID: ReadingPace.catechismSittingID(3),
            containerID: ReadingPace.catechismContainerID("Prologue"),
            duration: 90,
            isFirstInContainer: true,
            defaults: defaults
        )
        ReadingPace.reset(in: defaults)
        XCTAssertNil(ReadingPace.duration(for: ReadingPace.catechismSittingID(3), defaults: defaults))
        XCTAssertNil(ReadingPace.startedAt(containerID: ReadingPace.catechismContainerID("Prologue"), defaults: defaults))
    }

    func testInsightOptionsUseRecordedPace() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_735_689_600) // January 1, 2025
        let snapshot = ReadingPaceSnapshot(
            durations: [120, 180],
            completedSittings: 2,
            remainingSittings: 4,
            startedAt: calendar.date(byAdding: .day, value: -9, to: now),
            containerKind: "part"
        )

        let options = ReadingInsight.options(for: snapshot, now: now, calendar: calendar)
        let byID = Dictionary(uniqueKeysWithValues: options.map { ($0.id, $0) })

        XCTAssertEqual(Set(byID.keys), ["spent", "left", "finish", "typical", "days"])
        XCTAssertEqual(byID["spent"]?.value, "5 minutes")
        XCTAssertEqual(byID["spent"]?.accessibilityLabel, "You've spent 5 minutes reading this part so far")
        XCTAssertEqual(byID["left"]?.value, "About 10 minutes")
        XCTAssertEqual(byID["left"]?.accessibilityLabel, "You have about 10 minutes left to finish this part")
        XCTAssertEqual(byID["finish"]?.value, "January 5")
        XCTAssertEqual(byID["typical"]?.value, "About 3 minutes")
        XCTAssertEqual(byID["days"]?.value, "10 days")
        XCTAssertEqual(byID["days"]?.accessibilityLabel, "You've been reading this part for 10 days")
    }

    func testPartialHistoryOmitsTotalsThatWouldBeWrong() {
        let snapshot = ReadingPaceSnapshot(
            durations: [300],
            completedSittings: 8,
            remainingSittings: 2,
            startedAt: nil,
            containerKind: "book"
        )
        let ids = Set(ReadingInsight.options(for: snapshot).map(\.id))
        XCTAssertEqual(ids, ["left", "finish"])
    }
}
