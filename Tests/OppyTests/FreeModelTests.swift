import XCTest
@testable import Oppy

/// Stands in for Ollama's setup API.
private final class FakeOllama: URLProtocol {
    static var pull = ""
    static var models: [String] = []
    static var created: JSON = [:]

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "ollama.test" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        var body = Self.pull
        switch request.url!.lastPathComponent {
        case "tags": body = #"{"models":[\#(Self.models.map { #"{"name":"\#($0)"}"# }.joined(separator: ","))]}"#
        case "create":
            if let stream = request.httpBodyStream {
                stream.open()
                Self.created = (try? JSONSerialization.jsonObject(with: stream)) as? JSON ?? [:]
            }
            Self.models = ["\(Self.created["model"] ?? ""):latest"]
            body = #"{"status":"success"}"#
        default: break
        }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                            cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
final class FreeModelTests: XCTestCase {
    override func setUp() async throws {
        Keychain.service = "Oppy-tests"
        URLProtocol.registerClass(FakeOllama.self)
        FakeOllama.models = []
        FakeOllama.created = [:]
    }

    override func tearDown() async throws { URLProtocol.unregisterClass(FakeOllama.self) }

    func testInstallsWithEnoughContext() async throws {
        let m = LocalModel(base: "http://ollama.test", memoryGB: 24)
        await m.refresh()
        XCTAssertEqual(m.state, .missing)
        FakeOllama.pull = "{\"status\":\"pulling\",\"total\":10,\"completed\":4}\n{\"status\":\"success\"}\n"
        try await m.install()
        XCTAssertEqual(FakeOllama.created["from"] as? String, K.Local.large.model)
        XCTAssertEqual((FakeOllama.created["parameters"] as? JSON)?["num_ctx"] as? Int, K.Local.large.context)
    }

    func testBrokenDownloadIsNotReady() async {
        let m = LocalModel(base: "http://ollama.test", memoryGB: 16)
        XCTAssertEqual(m.choice.model, K.Local.small.model)
        for body in ["{\"error\":\"no space left\"}\n", "{\"status\":\"pulling\",\"total\":10,\"completed\":4}\n"] {
            FakeOllama.pull = body
            do { try await m.install(); XCTFail("should fail: \(body)") } catch {}
            XCTAssertTrue(FakeOllama.created.isEmpty)
        }
    }

    func testSwitchingKeepsEachServicesKeyApart() {
        let s = AppSettings.shared
        s.selectLLM("OpenAI")
        s.llmKey = "openai-test"
        s.useFree(K.Free.openRouter)
        XCTAssertTrue(s.isUsing(K.Free.openRouter))
        XCTAssertNotEqual(s.llmKey, "openai-test")
        s.useFree(K.Free.local)
        XCTAssertTrue(s.llmBaseURL.isLocalURL)
        XCTAssertEqual(s.llmModel, K.Local.name)
        s.selectLLM("OpenAI")
        XCTAssertEqual(s.llmKey, "openai-test")
        s.llmKey = ""
    }

    func testFreeModelsCostNothing() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("usage-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let meter = UsageMeter(file: file)
        meter.add(["prompt_tokens": 5], model: K.Free.openRouter.model, local: false)
        XCTAssertEqual(meter.today.unpriced, 0)
        XCTAssertEqual(meter.today.dollars, 0)
    }
}
