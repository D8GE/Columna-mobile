import XCTest
@testable import Columna

final class BibleReaderBarMarginsTests: XCTestCase {
    func testNoVerticalBarLeavesThePageFullBleed() {
        let margins = BibleReaderBarMargins.resolving(
            edge: nil,
            safeLeading: 12,
            safeTrailing: 80
        )
        XCTAssertEqual(margins, .none)
    }

    func testTrailingBarUsesOnlyTheTrailingSafeArea() {
        let margins = BibleReaderBarMargins.resolving(
            edge: .trailing,
            safeLeading: 16,
            safeTrailing: 84
        )
        XCTAssertEqual(margins, BibleReaderBarMargins(leading: 0, trailing: 84))
    }

    func testLeadingBarUsesOnlyTheLeadingSafeArea() {
        let margins = BibleReaderBarMargins.resolving(
            edge: .leading,
            safeLeading: 72,
            safeTrailing: 20
        )
        XCTAssertEqual(margins, BibleReaderBarMargins(leading: 72, trailing: 0))
    }

    func testNegativeInsetsDoNotPushThePage() {
        let margins = BibleReaderBarMargins.resolving(
            edge: .trailing,
            safeLeading: -4,
            safeTrailing: -8
        )
        XCTAssertEqual(margins, .none)
    }
}
