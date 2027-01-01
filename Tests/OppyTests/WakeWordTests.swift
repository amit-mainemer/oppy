import XCTest
@testable import Oppy

final class WakeWordTests: XCTestCase {
    func testRecognizesSpellings() {
        for s in ["Oppy", "oppy open Safari", "Hey Oppy", "hey, Oppie", "Opie stop", "Hey Opi", "so hey oppy stop", "Hey happy, open Safari",
                  "Hey Hoppy", "Nice. Oppy, stop", "היי אופי תפתח", "אופי, תפתח", "הי אופי"] {
            XCTAssertNotNil(WakeWord.range(in: s), s)
        }
    }

    func testIgnoresOrdinarySpeech() {
        for s in ["happy birthday", "hey happy birthday", "hey happy new year", "I'm happy", "copy that", "a floppy disk", "open Safari", "the option",
                  "I saw oppy there", "יש לו אופי טוב", "באופייה", "opinion", "hey open it"] {
            XCTAssertNil(WakeWord.range(in: s), s)
        }
    }

    func testGoodbye() {
        for s in ["Bye Oppy", "Bye, Opie.", "Goodbye Oppy!", "By Oppy", "Bye happy", "Bye-bye", "OK bye Oppy", "ביי אופי", "להתראות"] {
            XCTAssertTrue(WakeWord.isGoodbye(s), s)
        }
        for s in ["buy milk", "by the way", "buy the Oppy movie", "say goodbye to Dana in Slack", "Oppy", "Hey Oppy", "", "stand by"] {
            XCTAssertFalse(WakeWord.isGoodbye(s), s)
        }
    }

    func testFollowUps() {
        XCTAssertTrue(WakeWord.isNoise("Thank you."))
        XCTAssertFalse(WakeWord.isNoise("open Safari"))
        XCTAssertEqual(WakeWord.command(in: "Hey Oppy, open Safari", searchPrefix: K.Wake.followUpPrefix), "open Safari")
        XCTAssertEqual(WakeWord.command(in: "find the Oppy movie poster", searchPrefix: K.Wake.followUpPrefix),
                       "find the Oppy movie poster")
    }

    func testStripsWakeWord() {
        XCTAssertEqual(WakeWord.command(in: "Hey Oppy, open Safari."), "open Safari.")
        XCTAssertEqual(WakeWord.command(in: "היי אופי, תפתח לי טבלה"), "תפתח לי טבלה")
        XCTAssertEqual(WakeWord.command(in: "Oppy open Safari"), "open Safari")
        XCTAssertEqual(WakeWord.command(in: "Oppy."), "")
        XCTAssertEqual(WakeWord.command(in: "Hey, Oppy!"), "")
        XCTAssertEqual(WakeWord.command(in: "open Safari"), "open Safari")
        XCTAssertEqual(WakeWord.command(in: "search for Oppy"), "search for Oppy")
    }
}
