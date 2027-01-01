import XCTest
@testable import WallE

final class WakeWordTests: XCTestCase {
    func testRecognizesSpellings() {
        for s in ["Wall-E", "wall e open Safari", "Hey Wally", "WALL·E", "so walle stop", "WallE", "walle", "Wally", "Wall E", "Walley", "walle open Safari", "וול-אי תפתח", "וואלי תפתח", "וול E תפתח"] {
            XCTAssertNotNil(WakeWord.range(in: s), s)
        }
    }

    func testIgnoresOrdinarySpeech() {
        for s in ["the wall is white", "wall every day", "on the wall I saw it", "Walter called", "wallet", "volume", "תשלח לי ולאמא"] {
            XCTAssertNil(WakeWord.range(in: s), s)
        }
    }

    func testGoodbye() {
        for s in ["Bye Wall-E", "Bye, Wally.", "Goodbye WallE!", "By Wally", "Bye-bye", "OK bye Wall-E", "ביי וול-אי", "להתראות"] {
            XCTAssertTrue(WakeWord.isGoodbye(s), s)
        }
        for s in ["buy milk", "by the way", "buy the Wall-E movie", "say goodbye to Dana in Slack", "Wall-E", "", "stand by"] {
            XCTAssertFalse(WakeWord.isGoodbye(s), s)
        }
    }

    func testFollowUps() {
        XCTAssertTrue(WakeWord.isNoise("Thank you."))
        XCTAssertFalse(WakeWord.isNoise("open Safari"))
        XCTAssertEqual(WakeWord.command(in: "Hey Wall-E, open Safari", searchPrefix: K.Wake.followUpPrefix), "open Safari")
        XCTAssertEqual(WakeWord.command(in: "find the Wall-E movie poster", searchPrefix: K.Wake.followUpPrefix),
                       "find the Wall-E movie poster")
    }

    func testStripsWakeWord() {
        XCTAssertEqual(WakeWord.command(in: "Hey Wall-E, open Safari."), "open Safari.")
        XCTAssertEqual(WakeWord.command(in: "וול-אי, תפתח לי טבלה"), "תפתח לי טבלה")
        XCTAssertEqual(WakeWord.command(in: "WallE open Safari"), "open Safari")
        XCTAssertEqual(WakeWord.command(in: "Wall-E."), "")
        XCTAssertEqual(WakeWord.command(in: "Hey, Wall-E!"), "")
        XCTAssertEqual(WakeWord.command(in: "open Safari"), "open Safari")
        XCTAssertEqual(WakeWord.command(in: "search for Wall-E"), "search for Wall-E")
    }
}
