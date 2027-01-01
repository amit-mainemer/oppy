import XCTest
@testable import WallE

@MainActor
final class UsageTests: XCTestCase {
    func testAddsUpCostAndStartsOverEachDay() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("usage-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        var date = Date(timeIntervalSince1970: 1_800_000_000)
        let m = UsageMeter(file: file, now: { date })
        let usage: JSON = ["prompt_tokens": 1_000_000, "completion_tokens": 100_000,
                           "prompt_tokens_details": ["cached_tokens": 800_000]]
        m.add(usage, model: "gpt-5.6-sol", local: false)
        XCTAssertEqual(m.today.dollars, 1 + 0.4 + 3, accuracy: 0.0001)
        m.add(usage, model: "some-model", local: false)
        m.add(usage, model: "llama", local: true)
        XCTAssertEqual(m.today.unpriced, 1)
        XCTAssertEqual(UsageMeter(file: file, now: { date }).today, m.today)
        XCTAssertTrue(m.label.contains("about $4.40"), m.label)
        date.addTimeInterval(86_400)
        XCTAssertEqual(m.label, "Cost today: $0.00")
    }
}
