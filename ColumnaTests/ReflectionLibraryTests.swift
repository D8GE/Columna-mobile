import XCTest
@testable import Columna

final class ReflectionLibraryTests: XCTestCase {
    func testEmptyQueryMatchesEveryReflection() {
        XCTAssertTrue(ReflectionLibrary.matches(title: "Night prayer", body: "Keep us, Lord.", query: "  "))
    }

    func testSearchLooksThroughTitleAndBody() {
        XCTAssertTrue(ReflectionLibrary.matches(title: "Night prayer", body: "Keep us, Lord.", query: "night"))
        XCTAssertTrue(ReflectionLibrary.matches(title: "Night prayer", body: "Keep us, Lord.", query: "Lord"))
        XCTAssertFalse(ReflectionLibrary.matches(title: "Night prayer", body: "Keep us, Lord.", query: "rosary"))
    }

    func testBlankTitleFallsBackGently() {
        XCTAssertEqual(ReflectionLibrary.resolvedTitle("  "), "Reflection")
        XCTAssertEqual(ReflectionLibrary.resolvedTitle("", fallback: "Day 1"), "Day 1")
        XCTAssertEqual(ReflectionLibrary.resolvedTitle("  Evening  "), "Evening")
    }

    func testPinnedReflectionsSortAboveNewerUnpinnedOnes() {
        let olderPinned = Reflection(
            title: "Pinned prayer",
            body: "Stay with us.",
            createdAt: Date(timeIntervalSince1970: 100),
            isPinned: true,
            pinnedAt: Date(timeIntervalSince1970: 150)
        )
        let newer = Reflection(
            title: "Today",
            body: "A quiet sitting.",
            createdAt: Date(timeIntervalSince1970: 200)
        )

        XCTAssertEqual(
            ReflectionLibrary.sorted([newer, olderPinned]).map(\.title),
            ["Pinned prayer", "Today"]
        )
    }

    func testMoreRecentlyPinnedNotesComeFirst() {
        let firstPin = Reflection(
            title: "First pin",
            body: "One",
            createdAt: Date(timeIntervalSince1970: 100),
            isPinned: true,
            pinnedAt: Date(timeIntervalSince1970: 120)
        )
        let secondPin = Reflection(
            title: "Second pin",
            body: "Two",
            createdAt: Date(timeIntervalSince1970: 110),
            isPinned: true,
            pinnedAt: Date(timeIntervalSince1970: 180)
        )

        XCTAssertEqual(
            ReflectionLibrary.sorted([firstPin, secondPin]).map(\.title),
            ["Second pin", "First pin"]
        )
    }
}
