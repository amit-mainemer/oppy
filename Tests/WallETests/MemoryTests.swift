import XCTest
@testable import WallE

@MainActor
final class MemoryTests: XCTestCase {
    private var root: URL!
    private var date = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUp() async throws {
        Keychain.service = "WallE-tests"
        root = FileManager.default.temporaryDirectory.appendingPathComponent("walle-\(UUID().uuidString)")
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: root) }

    private func open() -> MemoryStore { MemoryStore(root: root, now: { self.date }) }

    func testSurvivesRestart() throws {
        let a = open()
        a.record(user: "open seeya", reply: "Opened.", actions: ["opened ~/Projects/seeya"])
        try a.remember("Projects live in ~/Projects")
        let context = open().context()
        XCTAssertTrue(context.contains("open seeya"))
        XCTAssertTrue(context.contains("~/Projects/seeya"))
        XCTAssertTrue(context.contains("Projects live in"))
    }

    func testNewDayStartsFreshAndOldDaysExpire() {
        let s = open()
        s.record(user: "first task", reply: "ok", actions: [])
        date.addTimeInterval(86_400)
        XCTAssertTrue(s.context().contains("Last active day"))
        XCTAssertTrue(s.today.isEmpty)
        date.addTimeInterval(86_400 * 8)
        XCTAssertEqual(s.context(), "")
    }

    func testFactsReplaceDedupeAndForget() throws {
        let s = open()
        let f = try s.remember("Likes Chrome")
        try s.remember("likes chrome")
        XCTAssertEqual(s.facts.count, 1)
        let g = try s.remember("Likes Safari", replacing: s.facts[0].id)
        XCTAssertEqual(s.facts.map(\.text), ["Likes Safari"])
        XCTAssertFalse(s.forget(f.id))
        XCTAssertTrue(s.forget(g.id))
        XCTAssertTrue(open().facts.isEmpty)
    }

    func testNeverStoresSecrets() {
        let s = open()
        XCTAssertThrowsError(try s.remember("my password is hunter2"))
        XCTAssertThrowsError(try s.remember("הסיסמה שלי היא 1234"))
        s.record(user: "use sk-abcdefghijklmnop1234", reply: "ok", actions: ["ran `curl -H 'Authorization: Bearer abcdefghijklmnop'`"])
        XCTAssertFalse(s.context().contains("abcdefghijklmnop"))
    }

    func testTranscriptLogsRedactsAndClears() throws {
        AppSettings.shared.memoryEnabled = true
        let s = open()
        s.transcript.add(.heard, "open spotlight")
        s.transcript.add(.tool, "run_shell sk-abcdefghijklmnop1234")
        let text = try String(contentsOf: s.transcript.file, encoding: .utf8)
        XCTAssertTrue(text.contains("HEARD    open spotlight"))
        XCTAssertFalse(text.contains("abcdefghijklmnop"))
        let mode = try FileManager.default.attributesOfItem(atPath: s.transcript.file.path)[.posixPermissions] as? Int
        XCTAssertEqual(mode, 0o600)
        s.clearToday()
        XCTAssertFalse(FileManager.default.fileExists(atPath: s.transcript.file.path))
    }

    func testSummaryReplacesOldTurnsOnlyIfUnchanged() {
        let s = open()
        let keep = K.Memory.keepTurnsAfterCompact, n = K.Memory.maxTurns + 1
        for i in 0..<n { s.record(user: "task \(i)", reply: "ok", actions: []) }
        let old = s.turnsToCompact
        XCTAssertEqual(old.count, n - keep)
        s.record(user: "task \(n)", reply: "ok", actions: [])
        s.applySummary("Did tasks 0-7", replacing: old)
        XCTAssertEqual(s.today.turns.first?.user, "task \(n - keep)")
        XCTAssertEqual(s.today.turns.last?.user, "task \(n)")
        s.applySummary("stale", replacing: old)
        XCTAssertEqual(s.today.summary, "Did tasks 0-7")
    }
}
