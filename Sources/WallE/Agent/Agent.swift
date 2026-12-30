import Foundation

@MainActor
final class Agent {
    private struct Turn { let user: String; let reply: String; let at: Date }
    private var memory: [Turn] = []

    func run(_ task: String, ui: AgentUI) async throws -> String {
        let s = AppSettings.shared
        let llm = LLMClient.current
        let tools = ToolRunner(ui: ui)
        memory.removeAll { Date().timeIntervalSince($0.at) > K.Agent.memoryTTL }

        var messages: [JSON] = [["role": "system", "content": Prompt.system()]]
        for t in memory.suffix(K.Agent.memoryTurns) {
            messages.append(["role": "user", "content": t.user])
            messages.append(["role": "assistant", "content": t.reply])
        }
        messages.append(["role": "user", "content": try await userContent(task, screenshot: s.sendScreenshots)])

        for _ in 0..<max(1, s.maxSteps) {
            try Task.checkCancellation()
            ui.thinking()
            let msg = try await llm.chat(messages, tools: ToolSchemas.all)
            try Task.checkCancellation()
            let calls = Self.normalize(msg["tool_calls"] as? [JSON] ?? [])
            let text = (msg["content"] as? String)?.trimmed ?? ""

            var assistant: JSON = ["role": "assistant", "content": text.isEmpty ? NSNull() : text]
            if !calls.isEmpty { assistant["tool_calls"] = calls }
            messages.append(assistant)

            if calls.isEmpty {
                let reply = Prompt.cleanReply(text)
                memory.append(Turn(user: task, reply: reply, at: Date()))
                return reply
            }

            var images: [JSON] = []
            for call in calls {
                try Task.checkCancellation()
                let fn = call["function"] as? JSON ?? [:]
                let result = await tools.run(fn["name"] as? String ?? "", Self.arguments(fn["arguments"]))
                messages.append(["role": "tool", "tool_call_id": call["id"] as? String ?? "", "content": result.text])
                if let img = result.image { images.append(img) }
            }
            if !images.isEmpty {
                messages.append(["role": "user", "content": [["type": "text", "text": "Screenshot:"]] + images])
            }
        }
        return "Stopped after \(s.maxSteps) steps."
    }

    func reset() { memory.removeAll() }

    private func userContent(_ task: String, screenshot: Bool) async throws -> Any {
        guard screenshot, let shot = try? await Screen.capture() else { return task }
        return [["type": "text", "text": task], ["type": "text", "text": shot.caption], shot.imagePart]
    }

    /// Ensures ids exist and arguments are JSON strings, as OpenAI-style APIs expect.
    private static func normalize(_ calls: [JSON]) -> [JSON] {
        calls.map { call in
            var c = call
            if (c["id"] as? String ?? "").isEmpty { c["id"] = "call_\(UUID().uuidString.prefix(8))" }
            c["type"] = "function"
            if var fn = c["function"] as? JSON, !(fn["arguments"] is String) {
                let obj = fn["arguments"] ?? [:]
                let data = (try? JSONSerialization.data(withJSONObject: obj)) ?? Data("{}".utf8)
                fn["arguments"] = String(decoding: data, as: UTF8.self)
                c["function"] = fn
            }
            return c
        }
    }

    private static func arguments(_ raw: Any?) -> JSON {
        if let dict = raw as? JSON { return dict }
        guard let s = raw as? String, let data = s.data(using: .utf8) else { return [:] }
        return (try? JSONSerialization.jsonObject(with: data) as? JSON) ?? [:]
    }
}
