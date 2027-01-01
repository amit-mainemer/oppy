import AppKit

/// Sets up a free model on this Mac through Ollama. Only setup uses Ollama's own API; chatting stays OpenAI-compatible.
@MainActor
final class LocalModel: ObservableObject {
    static let shared = LocalModel()

    enum State: Equatable { case checking, noOllama, stopped, missing, downloading(Double), ready }

    @Published private(set) var state = State.checking
    @Published private(set) var error: String?
    private let base: String
    private let memoryGB: Int
    private var job: Task<Void, Never>?

    init(base: String = K.Local.url, memoryGB: Int = Int(ProcessInfo.processInfo.physicalMemory >> 30)) {
        self.base = base
        self.memoryGB = memoryGB
    }

    /// The larger model needs room next to the user's other apps.
    var choice: K.Local.Choice { memoryGB >= K.Local.largeMemoryGB ? K.Local.large : K.Local.small }
    var fitsThisMac: Bool { memoryGB >= K.Local.minMemoryGB }

    func refresh() async {
        if case .downloading = state { return }
        guard let models = await installed() else {
            state = Self.ollamaApp == nil ? .noOllama : .stopped
            return
        }
        state = models.contains { $0 == K.Local.name || $0 == K.Local.name + ":latest" } ? .ready : .missing
    }

    func openOllama() {
        guard let app = Self.ollamaApp else { return }
        NSWorkspace.shared.openApplication(at: app, configuration: .init())
    }

    func download(then done: @escaping () -> Void) {
        guard job == nil else { return }
        error = nil
        state = .downloading(0)
        job = Task {
            do {
                try await install()
                state = .ready
                done()
            } catch {
                state = .missing
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
            job = nil
        }
    }

    func cancel() { job?.cancel() }

    func install() async throws {
        let (lines, resp) = try await URLSession.shared.bytes(for: request("pull", ["model": choice.model]))
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw OppyError("Ollama couldn't start the download.") }
        var finished = false
        for try await line in lines.lines {
            guard let event = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? JSON else { continue }
            if let message = event["error"] as? String { throw OppyError(message) }
            if let total = event["total"] as? Double, total > 0, let completed = event["completed"] as? Double {
                state = .downloading(min(1, completed / total))
            }
            if event["status"] as? String == "success" { finished = true }
        }
        guard finished else { throw OppyError("The download stopped early. Try again to continue it.") }
        // Ollama's default context can be too short for Oppy's tools, and the chat API can't change it.
        let (data, created) = try await URLSession.shared.data(for: request("create", [
            "model": K.Local.name, "from": choice.model, "stream": false, "parameters": ["num_ctx": choice.context],
        ]))
        guard (created as? HTTPURLResponse)?.statusCode == 200 else {
            throw OppyError("Ollama couldn't prepare the model: \(String(decoding: data, as: UTF8.self).clipped(120))")
        }
    }

    private func installed() async -> [String]? {
        guard let url = URL(string: base + "/api/tags"),
              let (data, _) = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: K.Local.checkTimeout)),
              let json = try? JSONSerialization.jsonObject(with: data) as? JSON else { return nil }
        return (json["models"] as? [JSON] ?? []).compactMap { $0["name"] as? String }
    }

    private func request(_ path: String, _ body: JSON) throws -> URLRequest {
        guard let url = URL(string: "\(base)/api/\(path)") else { throw OppyError("Bad Ollama address.") }
        var req = URLRequest(url: url, timeoutInterval: K.Local.downloadTimeout)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }

    private static var ollamaApp: URL? {
        K.Local.appIDs.lazy.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first
    }
}
