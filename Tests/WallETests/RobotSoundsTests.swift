import XCTest
@testable import WallE

final class RobotSoundsTests: XCTestCase {
    func testCuesAreShortAndStartAndEndQuietly() {
        for cue in RobotSounds.Cue.allCases {
            for notes in RobotSounds.variants(cue) {
                let s = RobotSounds.render(notes)
                XCTAssertLessThan(RobotSounds.duration(notes), 0.5)
                XCTAssertGreaterThan(s.max() ?? 0, 10_000)
                XCTAssertLessThan(abs(Int(s.first ?? 0)), 500)
                XCTAssertLessThan(abs(Int(s.last ?? 0)), 500)
            }
        }
    }
}
