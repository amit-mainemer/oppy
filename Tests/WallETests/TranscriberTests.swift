import XCTest
@testable import WallE

@MainActor
final class TranscriberTests: XCTestCase {
    func testRetriesOnlyForLanguagesTheUserDoesNotSpeak() {
        let polish: JSON = ["language_probabilities": ["pl": 0.6, "en": 0.3, "he": 0.05]]
        XCTAssertEqual(Transcriber.betterLanguage(polish, spoken: ["en", "he"]), "en")
        XCTAssertNil(Transcriber.betterLanguage(["language_probabilities": ["he": 0.9]], spoken: ["en", "he"]))
        XCTAssertNil(Transcriber.betterLanguage([:], spoken: ["en"]))
    }

    func testCleansDialogueDashesAndTags() {
        XCTAssertEqual(Transcriber.clean(" - open Spotlight\n"), "open Spotlight")
        XCTAssertEqual(Transcriber.clean("[BLANK_AUDIO]"), "")
        XCTAssertEqual(Transcriber.clean("open wall-e - now"), "open wall-e - now")
    }
}
