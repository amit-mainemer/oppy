import XCTest
@testable import Oppy

@MainActor
final class LongTaskTests: XCTestCase {
    private var dir: URL!

    override func setUp() async throws {
        Keychain.service = "Oppy-tests"
        URLProtocol.registerClass(FakeLLM.self)
        FakeLLM.requests = []
        FakeLLM.replies = []
        AppSettings.shared.llmBaseURL = "https://fake.test/v1"
        AppSettings.shared.sendScreenshots = false
        AppSettings.shared.memoryEnabled = true
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("oppy-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        URLProtocol.unregisterClass(FakeLLM.self)
        AppSettings.shared.maxSteps = K.Defaults.maxSteps
        try? FileManager.default.removeItem(at: dir)
    }

    private func call(_ name: String, _ args: JSON) -> JSON {
        ["content": NSNull(), "tool_calls": [["id": "1", "type": "function", "function": ["name": name, "arguments": args]]]]
    }

    private func plan(_ statuses: String...) -> JSON {
        call("plan", ["steps": statuses.enumerated().map { ["step": "step \($0 + 1)", "status": $1] }])
    }

    private func run(_ task: String) async throws -> String {
        try await Agent(memory: MemoryStore(root: dir.appendingPathComponent("m"))).run(task, ui: FakeUI())
    }

    private func lastMessage(_ request: JSON) -> String { ((request["messages"] as? [JSON])?.last?["content"] as? String) ?? "" }

    func testKeepsGoingUntilThePlanIsDone() async throws {
        FakeLLM.replies = [plan("pending", "pending"), ["content": "I'll look it up now."], call("wait", ["seconds": 0]),
                           plan("done", "pending"), ["content": "Found it."], plan("done", "done"), ["content": "All done."]]
        let reply = try await run("compare prices and make a table")
        XCTAssertEqual(reply, "All done.")
        XCTAssertEqual(FakeLLM.requests.count, 7)
        XCTAssertTrue(lastMessage(FakeLLM.requests[2]).contains("step 1; step 2"))
        XCTAssertTrue(lastMessage(FakeLLM.requests[5]).contains("still open: step 2."))
    }

    func testReminderGivesUpWithoutProgress() async throws {
        FakeLLM.replies = [plan("pending")] + Array(repeating: ["content": "Can't."], count: 10)
        let reply = try await run("impossible")
        XCTAssertEqual(reply, "Can't.")
        XCTAssertEqual(FakeLLM.requests.count, 2 + K.Agent.maxReminders)
    }

    func testBlockedStepsMayFinish() async throws {
        FakeLLM.replies = [plan("done", "blocked"), ["content": "One site was down."]]
        let reply = try await run("check two sites")
        XCTAssertEqual(reply, "One site was down.")
    }

    func testLongTaskRunsToTheLimitThenReports() async throws {
        XCTAssertEqual(K.Defaults.maxSteps, 30)
        AppSettings.shared.maxSteps = 30
        FakeLLM.replies = Array(repeating: call("wait", ["seconds": 0]), count: 30) + [["content": "Half done. Say continue."]]
        let reply = try await run("a very long task")
        XCTAssertEqual(reply, "Half done. Say continue.")
        XCTAssertEqual(FakeLLM.requests.count, 31)
        XCTAssertTrue(lastMessage(FakeLLM.requests[30]).contains("all 30 actions"))
    }

    /// Uses the real web; run with OPPY_LIVE=1.
    func testLiveSearchAndRead() async throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment["OPPY_LIVE"] == nil, "Needs the network")
        let found = try await Web.search("Opportunity Mars rover wikipedia")
        XCTAssertTrue(found.contains("https://"), found)
        let page = try await Web.read("https://en.wikipedia.org/wiki/Opportunity_(rover)")
        XCTAssertTrue(page.contains("Mars") && page.contains("Call again with start"), page)
        let next = try await Web.read("https://en.wikipedia.org/wiki/Opportunity_(rover)", from: K.Web.maxText)
        XCTAssertNotEqual(page.suffix(500), next.suffix(500))
    }

    func testReadsPagesAsText() {
        let html = "<head><title>x</title></head><body><script>var a=1</script><h1>Flats &amp; prices</h1><table><tr><td>Rooms</td><td>3</td></tr></table><p>&#8362;2.2M&nbsp;now</p></body>"
        XCTAssertEqual(Web.plain(html), "Flats & prices\nRooms | 3 |\n₪2.2M now")
    }

    func testReadsSearchResultsWithoutAds() {
        let html = """
        <div class="result__body"><a class="result__a" href="https://duckduckgo.com/y.js?ad=1">Ad</a></div>
        <div class="result__body"><a rel="nofollow" class="result__a" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fexample.com%2Fa%3Fb%3D1&amp;rut=2">A <b>page</b></a>
        <a class="result__snippet" href="x">Good &#x27;info&#x27;</a></div>
        """
        XCTAssertEqual(Web.results(html), ["A page\nhttps://example.com/a?b=1\nGood 'info'"])
    }
}
