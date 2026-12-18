import XCTest
@testable import Tembr

final class RussianTitleNormalizerTests: XCTestCase {
    func testRussianTranscriptionAndSeparators() {
        XCTAssertEqual(
            RussianTitleNormalizer.normalize("molodojj-platon-feat-poshlaja-molli"),
            "молодой платон feat пошлая молли"
        )
    }

    func testEnglishTitleAndApostropheStayEnglish() {
        XCTAssertEqual(
            RussianTitleNormalizer.normalize("don039t-play-bae"),
            "don’t play bae"
        )
    }

    func testMixedLatinArtistNicknameIsNotForcedIntoCyrillic() {
        XCTAssertEqual(RussianTitleNormalizer.normalize("Yanix"), "Yanix")
    }
}
