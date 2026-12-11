import XCTest
@testable import Columna

final class JourneyCalloutPlacementTests: XCTestCase {
    func testCenteredNodeNeedsNoShift() {
        let placement = JourneyCalloutPlacement.resolving(
            nodeX: 196.5,
            containerWidth: 393
        )
        XCTAssertEqual(placement.cardWidth, 252)
        XCTAssertEqual(placement.xShift, 0, accuracy: 0.001)
        XCTAssertEqual(placement.caretOffset, 0, accuracy: 0.001)
    }

    func testRightEdgeNodeClampsCardAndAlignsCaretWithNodeCenter() {
        let nodeX: CGFloat = 292.5
        let containerWidth: CGFloat = 393
        let placement = JourneyCalloutPlacement.resolving(
            nodeX: nodeX,
            containerWidth: containerWidth
        )

        let cardCenterX = nodeX + placement.xShift
        let cardRight = cardCenterX + placement.cardWidth / 2
        let caretCenterX = cardCenterX + placement.caretOffset

        XCTAssertEqual(cardRight, containerWidth - 16, accuracy: 0.001)
        XCTAssertEqual(caretCenterX, nodeX, accuracy: 0.001)
    }

    func testLeftEdgeNodeClampsCardAndAlignsCaretWithNodeCenter() {
        let nodeX: CGFloat = 100.5
        let containerWidth: CGFloat = 393
        let placement = JourneyCalloutPlacement.resolving(
            nodeX: nodeX,
            containerWidth: containerWidth
        )

        let cardCenterX = nodeX + placement.xShift
        let cardLeft = cardCenterX - placement.cardWidth / 2
        let caretCenterX = cardCenterX + placement.caretOffset

        XCTAssertEqual(cardLeft, 16, accuracy: 0.001)
        XCTAssertEqual(caretCenterX, nodeX, accuracy: 0.001)
    }

    func testNarrowContainerShrinksCardAndKeepsCaretWithinCornerBounds() {
        let nodeX: CGFloat = 220
        let containerWidth: CGFloat = 260
        let placement = JourneyCalloutPlacement.resolving(
            nodeX: nodeX,
            containerWidth: containerWidth
        )

        let cardCenterX = nodeX + placement.xShift
        XCTAssertEqual(placement.cardWidth, 228, accuracy: 0.001)
        XCTAssertEqual(cardCenterX, 130, accuracy: 0.001)
        XCTAssertEqual(cardCenterX - placement.cardWidth / 2, 16, accuracy: 0.001)
        XCTAssertEqual(cardCenterX + placement.cardWidth / 2, 244, accuracy: 0.001)
        // half (114) - cornerRadius (22) - caretWidth/2 (11) = 81
        XCTAssertEqual(placement.caretOffset, 81, accuracy: 0.001)
    }

    func testZeroContainerWidthDoesNotProduceNegativeWidth() {
        let placement = JourneyCalloutPlacement.resolving(
            nodeX: 96,
            containerWidth: 0
        )
        XCTAssertEqual(placement.cardWidth, 0)
        XCTAssertEqual(placement.caretOffset, 0)
    }
}
