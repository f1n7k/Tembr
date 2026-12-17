import XCTest
@testable import Tembr

final class EqualizerInteractionTests: XCTestCase {
    func testBandSelectionUsesHorizontalStartCoordinate() {
        XCTAssertEqual(EqualizerInteraction.bandIndex(forX: 0, width: 300, count: 6), 0)
        XCTAssertEqual(EqualizerInteraction.bandIndex(forX: 60, width: 300, count: 6), 1)
        XCTAssertEqual(EqualizerInteraction.bandIndex(forX: 180, width: 300, count: 6), 3)
        XCTAssertEqual(EqualizerInteraction.bandIndex(forX: 300, width: 300, count: 6), 5)
    }

    func testBandSelectionClampsOutsideCoordinates() {
        XCTAssertEqual(EqualizerInteraction.bandIndex(forX: -40, width: 300, count: 6), 0)
        XCTAssertEqual(EqualizerInteraction.bandIndex(forX: 400, width: 300, count: 6), 5)
        XCTAssertEqual(EqualizerInteraction.bandIndex(forX: 10, width: 300, count: 0), 0)
    }

    func testVerticalCoordinatesMapToDecibelsAndClamp() {
        XCTAssertEqual(EqualizerInteraction.gain(forY: 0, height: 240), 12)
        XCTAssertEqual(EqualizerInteraction.gain(forY: 120, height: 240), 0)
        XCTAssertEqual(EqualizerInteraction.gain(forY: 240, height: 240), -12)
        XCTAssertEqual(EqualizerInteraction.gain(forY: -50, height: 240), 12)
        XCTAssertEqual(EqualizerInteraction.gain(forY: 300, height: 240), -12)
    }

    func testGainRoundsToHalfDecibel() {
        XCTAssertEqual(EqualizerInteraction.gain(forY: 115, height: 240), 0.5)
        XCTAssertEqual(EqualizerInteraction.gain(forY: 125, height: 240), -0.5)
    }
}
