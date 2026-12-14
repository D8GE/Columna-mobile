import XCTest
@testable import Columna

final class WhatsNewAnnouncementTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "WhatsNewAnnouncementTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testDoesNotAutoPresentBeforeOnboardingCompletes() {
        XCTAssertFalse(WhatsNewAnnouncement.shouldAutoPresentWhatsNew(in: defaults))
    }

    func testAutoPresentsOnceForExistingUsersAfterOnboarding() {
        defaults.set(true, forKey: JourneyProgress.onboardingKey)

        XCTAssertTrue(WhatsNewAnnouncement.shouldAutoPresentWhatsNew(in: defaults))
        XCTAssertTrue(WhatsNewAnnouncement.shouldPresentSwitchTip(in: defaults))

        WhatsNewAnnouncement.markWhatsNewSeen(in: defaults)
        XCTAssertFalse(WhatsNewAnnouncement.shouldAutoPresentWhatsNew(in: defaults))
        XCTAssertTrue(WhatsNewAnnouncement.shouldPresentSwitchTip(in: defaults))

        WhatsNewAnnouncement.markSwitchTipSeen(in: defaults)
        XCTAssertFalse(WhatsNewAnnouncement.shouldPresentSwitchTip(in: defaults))
    }

    func testNewUsersFinishingOnboardingSkipUpdateAnnouncementAndSwitchTip() {
        WhatsNewAnnouncement.markSeenForNewUser(in: defaults)
        defaults.set(true, forKey: JourneyProgress.onboardingKey)

        XCTAssertFalse(WhatsNewAnnouncement.shouldAutoPresentWhatsNew(in: defaults))
        XCTAssertFalse(WhatsNewAnnouncement.shouldPresentSwitchTip(in: defaults))
    }
}
