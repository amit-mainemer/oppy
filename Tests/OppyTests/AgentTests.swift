import XCTest
@testable import Oppy

/// Plays scripted LLM replies so the whole agent loop runs offline.
private final class FakeLLM: URLProtocol {
    static var replies: [JSON] = []
    static var requests: [JSON] = []

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "fake.test" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        if let stream = request.httpBodyStream {
            stream.open()
            if let body = (try? JSONSerialization.jsonObject(with: stream)) as? JSON { Self.requests.append(body) }
        }
        let message = Self.replies.isEmpty ? ["content": "done"] : Self.replies.removeFirst()
        let data = try! JSONSerialization.data(withJSONObject: ["choices": [["message": message]]])
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                            cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
private final class FakeUI: AgentUI {
    var allow = true
    var asked: [String] = []
    func thinking() {}
    func status(_ text: String) {}
    func confirm(_ action: String) async -> Bool { asked.append(action); return allow }
}

@MainActor
final class AgentTests: XCTestCase {
    private var dir: URL!

    override func setUp() async throws {
        Keychain.service = "Oppy-tests"
        URLProtocol.registerClass(FakeLLM.self)
        FakeLLM.requests = []
        let s = AppSettings.shared
        s.llmBaseURL = "https://fake.test/v1"
        s.sendScreenshots = false
        s.memoryEnabled = true
        s.confirmPolicy = .risky
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("oppy-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        URLProtocol.unregisterClass(FakeLLM.self)
        try? FileManager.default.removeItem(at: dir)
    }

    private func call(_ name: String, _ args: JSON) -> JSON {
        ["content": NSNull(), "tool_calls": [["id": "1", "type": "function", "function": ["name": name, "arguments": args]]]]
    }

    func testNamesMissingAccessibility() async throws {
        try XCTSkipIf(Permissions.accessibility, "The test runner has Accessibility")
        FakeLLM.replies = [call("open_spotlight", [:]), ["content": "I can't do that."]]
        let reply = try await Agent(memory: MemoryStore(root: dir.appendingPathComponent("m"))).run("open spotlight", ui: FakeUI())
        XCTAssertTrue(reply.contains("Accessibility"), reply)
    }

    func testOpenMicIgnoresBackgroundTalk() async throws {
        FakeLLM.replies = [["content": "IGNORE."]]
        let store = MemoryStore(root: dir.appendingPathComponent("m"))
        let ui = FakeUI()
        let reply = try await Agent(memory: store).run("and now the weather", ui: ui, openMic: true)
        XCTAssertEqual(reply, K.Agent.ignoreReply)
        XCTAssertTrue(system(FakeLLM.requests[0]).contains("microphone stayed open"))
        XCTAssertFalse(store.context().contains("weather"))
    }

    private func system(_ request: JSON) -> String {
        ((request["messages"] as? [JSON])?.first?["content"] as? String) ?? ""
    }

    func testWorksThenRemembersAfterRestart() async throws {
        let file = dir.appendingPathComponent("note.txt").path
        FakeLLM.replies = [call("write_file", ["path": file, "content": "hi"]),
                           call("remember", ["fact": "Prefers short notes"]), ["content": "**Done.**"]]
        let ui = FakeUI()
        let reply = try await Agent(memory: MemoryStore(root: dir.appendingPathComponent("m"))).run("write a note", ui: ui)
        XCTAssertEqual(reply, "Done.")
        XCTAssertEqual(try String(contentsOfFile: file, encoding: .utf8), "hi")
        XCTAssertTrue(ui.asked.isEmpty)

        _ = try await Agent(memory: MemoryStore(root: dir.appendingPathComponent("m"))).run("continue", ui: ui)
        let prompt = system(FakeLLM.requests.last!)
        XCTAssertTrue(prompt.contains("write a note") && prompt.contains(file.suffix(30)))
        XCTAssertTrue(prompt.contains("Prefers short notes"))
    }

    func testFollowUpSeesEarlierResults() async throws {
        let file = dir.appendingPathComponent("plan.txt")
        try Files.write("budget is 500", to: file)
        FakeLLM.replies = [call("read_file", ["path": file.path]), ["content": "Read it."], ["content": "500."],
                           ["content": "Fresh."]]
        let store = MemoryStore(root: dir.appendingPathComponent("m"))
        let agent = Agent(memory: store)
        _ = try await agent.run("read my plan", ui: FakeUI())
        _ = try await agent.run("how much was it?", ui: FakeUI())
        let messages = FakeLLM.requests.last!["messages"] as! [JSON]
        XCTAssertEqual(messages.map { $0["role"] as? String }, ["system", "user", "assistant", "tool", "assistant", "user"])
        XCTAssertTrue((messages[3]["content"] as? String ?? "").contains("budget is 500"))

        store.clearToday()
        _ = try await agent.run("hello", ui: FakeUI())
        XCTAssertEqual((FakeLLM.requests.last!["messages"] as! [JSON]).count, 2)
    }

    func testChatExpiresAndStaysSmall() {
        var h = ChatHistory()
        let now = Date()
        for i in 0..<20 { h.add(task: "t\(i)", steps: [["role": "assistant", "content": "ok"]], now: now) }
        XCTAssertEqual(h.messages.count, K.Memory.maxChatExchanges * 2)
        h.expire(now: now.addingTimeInterval(60))
        XCTAssertFalse(h.messages.isEmpty)
        h.expire(now: now.addingTimeInterval(K.Memory.chatMinutes * 60 + 1))
        XCTAssertTrue(h.messages.isEmpty)
    }

    func testKnowsWhoItIsAndOnlyLooksWhenAsked() async throws {
        AppSettings.shared.sendScreenshots = true
        defer { AppSettings.shared.sendScreenshots = false }
        FakeLLM.replies = [["content": "I'm Oppy."]]
        _ = try await Agent(memory: MemoryStore(root: dir.appendingPathComponent("m"))).run("who are you?", ui: FakeUI())
        let messages = FakeLLM.requests[0]["messages"] as! [JSON]
        XCTAssertTrue(system(FakeLLM.requests[0]).contains("You are Oppy, a small yellow pixel-art robot"))
        XCTAssertEqual(messages.last?["content"] as? String, "who are you?")
    }

    func testSpotlightNeedsItsQuery() async {
        let runner = ToolRunner(ui: FakeUI(), memory: MemoryStore(root: dir.appendingPathComponent("m")))
        let specs = ToolSchemas.all(memory: true).compactMap { $0["function"] as? JSON }
        XCTAssertEqual(specs.count, ToolName.allCases.count)
        let spotlight = specs.first { $0["name"] as? String == "open_spotlight" }?["parameters"] as? JSON
        XCTAssertEqual(spotlight?["required"] as? [String], ["query"])
        let result = await runner.run("open_spotlight", [:])
        XCTAssertTrue(result.text.hasPrefix("Error:"), result.text)
    }

    func testChangesOwnSettingsButAsksForRiskyOnes() async {
        let s = AppSettings.shared, size = s.robotScale
        defer { s.robotScale = size; s.confirmPolicy = .risky }
        let ui = FakeUI()
        ui.allow = false
        let runner = ToolRunner(ui: ui, memory: MemoryStore(root: dir.appendingPathComponent("m")))
        let ok = await runner.run("oppy_settings", ["action": "set", "name": "robot_size", "value": "1.2"])
        XCTAssertEqual(s.robotScale, 1.2, ok.text)
        XCTAssertTrue(ui.asked.isEmpty)
        let bad = await runner.run("oppy_settings", ["action": "set", "name": "robot_size", "value": "9"])
        XCTAssertTrue(bad.text.hasPrefix("Error:"))
        _ = await runner.run("oppy_settings", ["action": "set", "name": "confirm_actions", "value": "never"])
        XCTAssertEqual(ui.asked.count, 1)
        XCTAssertEqual(s.confirmPolicy, .risky)
        XCTAssertTrue(Risk.isRisky(shell: "defaults write io.github.walle.WallE confirmPolicy never"))
        let list = await runner.run("oppy_settings", ["action": "list"])
        XCTAssertFalse(list.text.contains("http"))
    }

    func testReturnsProviderExtrasWithToolCalls() async throws {
        var first = call("wait", ["seconds": 0])
        var calls = first["tool_calls"] as! [JSON]
        calls[0]["extra_content"] = ["google": ["thought_signature": "sig"]]
        first["tool_calls"] = calls
        FakeLLM.replies = [first, ["content": "ok"]]
        _ = try await Agent(memory: MemoryStore(root: dir.appendingPathComponent("m"))).run("wait", ui: FakeUI())
        let sent = String(decoding: try JSONSerialization.data(withJSONObject: FakeLLM.requests[1]), as: UTF8.self)
        XCTAssertTrue(sent.contains("thought_signature"), "Gemini rejects tool calls sent back without it")
    }

    func testDeniedOverwriteKeepsFile() async throws {
        let file = dir.appendingPathComponent("keep.txt")
        try Files.write("original", to: file)
        FakeLLM.replies = [call("write_file", ["path": file.path, "content": "new"]), ["content": "Skipped."]]
        let ui = FakeUI()
        ui.allow = false
        _ = try await Agent(memory: MemoryStore(root: dir.appendingPathComponent("m"))).run("replace", ui: ui)
        XCTAssertEqual(ui.asked.count, 1)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "original")
    }

    func testStopInterruptsRunningCommand() async throws {
        FakeLLM.replies = [call("run_shell", ["command": "sleep 20"]), ["content": "should not get here"]]
        let store = MemoryStore(root: dir.appendingPathComponent("m"))
        let ui = FakeUI()
        let started = Date()
        let task = Task { try await Agent(memory: store).run("wait", ui: ui) }
        try await Task.sleep(nanoseconds: 700_000_000)
        task.cancel()
        let result = await task.result
        XCTAssertThrowsError(try result.get())
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
        XCTAssertEqual(FakeLLM.requests.count, 1)
        XCTAssertEqual(store.today.turns.last?.reply, "Cancelled by the user.")
    }

    func testEachServiceKeepsItsOwnKey() {
        let s = AppSettings.shared
        s.selectLLM("OpenAI")
        s.llmKey = "test-openai"
        s.selectLLM("Groq-missing")
        XCTAssertEqual(s.llmKey, "")
        s.selectLLM("OpenRouter")
        XCTAssertEqual(s.llmKey, "")
        s.selectLLM("OpenAI")
        XCTAssertEqual(s.llmKey, "test-openai")
        s.llmKey = ""
        Keychain.set("", for: "\(K.Keys.llmKey)@OpenAI")
    }

    func testEveryToolHasOneSchema() {
        let names = ToolSchemas.all(memory: true).compactMap { ($0["function"] as? JSON)?["name"] as? String }
        XCTAssertEqual(names.sorted(), ToolName.allCases.map(\.rawValue).sorted())
        XCTAssertTrue(JSONSerialization.isValidJSONObject(ToolSchemas.all(memory: true)))
    }
}
