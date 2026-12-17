import UserNotifications
import XCTest
@testable import Columna

final class ReadingLaunchTests: XCTestCase {
    func testReadingRemindersAskToOpenTheNextSitting() {
        let reminders = [
            (DailyReadingNotification.identifier, DailyReadingNotification.makeContent()),
            (StreakNightNotification.identifier, StreakNightNotification.makeContent()),
        ]
        for (identifier, content) in reminders {
            XCTAssertTrue(
                ReadingLaunch.requestsStart(
                    identifier: identifier,
                    userInfo: content.userInfo,
                    actionIdentifier: UNNotificationDefaultActionIdentifier
                )
            )
        }
    }

    func testAlreadyDeliveredRemindersStillOpenTheNextSitting() {
        let datedDaily = DailyReadingNotification.identifierPrefix + "2026-03-15"
        let datedStreak = StreakNightNotification.identifierPrefix + "2026-03-15"
        for identifier in [
            DailyReadingNotification.identifier,
            datedDaily,
            StreakNightNotification.identifier,
            datedStreak,
        ] {
            XCTAssertTrue(
                ReadingLaunch.requestsStart(
                    identifier: identifier,
                    userInfo: [:],
                    actionIdentifier: UNNotificationDefaultActionIdentifier
                )
            )
        }
    }

    func testDismissingAReminderDoesNotOpenAReading() {
        XCTAssertFalse(
            ReadingLaunch.requestsStart(
                identifier: DailyReadingNotification.identifier,
                userInfo: ReadingLaunch.userInfo,
                actionIdentifier: UNNotificationDismissActionIdentifier
            )
        )
    }

    func testOtherNotificationsDoNotOpenAReading() {
        XCTAssertFalse(
            ReadingLaunch.requestsStart(
                identifier: "columna.something-else",
                userInfo: [:],
                actionIdentifier: UNNotificationDefaultActionIdentifier
            )
        )
        XCTAssertFalse(
            ReadingLaunch.requestsStart(
                identifier: "columna.something-else",
                userInfo: [ReadingLaunch.userInfoKey: false],
                actionIdentifier: UNNotificationDefaultActionIdentifier
            )
        )
    }

    func testPropertyListFlagStillOpensAReading() {
        XCTAssertTrue(
            ReadingLaunch.requestsStart(
                identifier: "columna.something-else",
                userInfo: [ReadingLaunch.userInfoKey: NSNumber(value: true)],
                actionIdentifier: UNNotificationDefaultActionIdentifier
            )
        )
    }

    func testWidgetURLOpensTodaysSitting() {
        XCTAssertTrue(ReadingLaunch.requestsStart(url: ReadingLaunch.widgetURL))
        XCTAssertTrue(ReadingLaunch.requestsStart(url: URL(string: "COLUMNA://START-READING")!))
    }

    func testUnrelatedURLsDoNotOpenAReading() {
        XCTAssertFalse(ReadingLaunch.requestsStart(url: URL(string: "columna://bible/demo")!))
        XCTAssertFalse(ReadingLaunch.requestsStart(url: URL(string: "https://example.com/start-reading")!))
    }
}
