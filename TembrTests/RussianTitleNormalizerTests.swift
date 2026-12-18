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
            "don’t play, bae"
        )
    }

    func testKnownFilenameSeparatesArtistCreditsFromEnglishTitle() {
        let parsed = RussianTitleNormalizer.parseKnownFilename(
            "molodojj-platon-feat-poshlaja-molli-a-amp-yanix-don039t-play-bae"
        )
        XCTAssertEqual(parsed?.artist, "Молодой Платон feat. Пошлая молли & Yanix")
        XCTAssertEqual(parsed?.title, "don’t play, bae")
    }

    func testArtistAliasNormalizationPreservesStageNames() {
        XCTAssertEqual(
            RussianTitleNormalizer.normalizeArtistCredits("molodojj platon feat. poshlaja molli & Yanix"),
            "Молодой Платон feat. Пошлая молли & Yanix"
        )
    }

    func testMixedLatinArtistNicknameIsNotForcedIntoCyrillic() {
        XCTAssertEqual(RussianTitleNormalizer.normalize("Yanix"), "Yanix")
    }
}
