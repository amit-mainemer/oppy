import Foundation

@MainActor
final class Agent {
    private let memory: MemoryStore
    private var history = ChatHistory()

    init(memory: MemoryStore) { self.memory = memory }

    /// `openMic` marks speech heard without the wake word; returns `K.Agent.ignoreReply` when it wasn't for Oppy.
    func run(_ task: String, ui: AgentUI, openMic: Bool = false) async throws -> String {
        let tools = ToolRunner(ui: ui, memory: memory)
        memory.transcript.add(.request, "\(task)  [\(AppSettings.shared.llmModel)\(openMic ? ", open mic" : "")]")
        do {
            let reply = try await loop(task, tools: tools, ui: ui, openMic: openMic)
            memory.transcript.add(.reply, reply)
            if openMic, reply.hasPrefix(K.Agent.ignoreReply) { return K.Agent.ignoreReply }
            remember(task, reply, tools.actions)
            return reply
        } catch {
            let stopped = error is CancellationError || Task.isCancelled
            memory.transcript.add(.error, stopped ? "Stopped by the user." : error.localizedDescription)
            remember(task, stopped ? "Cancelled by the user." : "Failed: \(error.localizedDescription)", tools.actions)
            throw error
        }
    }

    private func remember(_ task: String, _ reply: String, _ actions: [String]) {
        guard AppSettings.shared.memoryEnabled else { return }
        memory.record(user: task, reply: reply, actions: actions)
        Task { await MemoryKeeper.tidy(memory) }
    }

    private func loop(_ task: String, tools: ToolRunner, ui: AgentUI, openMic: Bool) async throws -> String {
        let s = AppSettings.shared
        let llm = LLMClient.current
        let context = s.memoryEnabled ? memory.context() : nil
        let schemas = ToolSchemas.all(memory: s.memoryEnabled, canSee: s.sendScreenshots)

        // Also empties when memory is off, was cleared, or a new day started.
        if memory.today.isEmpty { history.clear() }
        history.expire()
        var messages: [JSON] = [["role": "system", "content": Prompt.system(memory: context, openMic: openMic,
                                                                                        model: s.llmModel, canSee: s.sendScreenshots, maxCalls: s.maxSteps)]]
        messages += history.messages
        messages.append(["role": "user", "content": task])
        let start = messages.count

        // Plan updates don't use up the limit, so turns are capped as well.
        var used = 0, turns = 0
        while used < max(1, s.maxSteps), turns < s.maxSteps * 2 {
            turns += 1
            try Task.checkCancellation()
            ui.thinking()
            let msg = try await llm.chat(messages, tools: schemas)
            try Task.checkCancellation()
            let calls = Self.normalize(msg["tool_calls"] as? [JSON] ?? [])
            let text = (msg["content"] as? String)?.trimmed ?? ""

            var assistant: JSON = ["role": "assistant", "content": text.isEmpty ? NSNull() : text]
            if !calls.isEmpty { assistant["tool_calls"] = calls }
            messages.append(assistant)

            if calls.isEmpty {
                if let reminder = tools.plan.reminder() {
                    memory.transcript.add(.result, reminder)
                    messages.append(["role": "user", "content": reminder])
                    continue
                }
                let reply = Prompt.cleanReply(text)
                if !(openMic && reply.hasPrefix(K.Agent.ignoreReply)) {
                    history.add(task: task, steps: Array(messages[start...]))
                }
                return reply
            }

            var images: [JSON] = []
            for call in calls {
                try Task.checkCancellation()
                let fn = call["function"] as? JSON ?? [:]
                if fn["name"] as? String != ToolName.plan.rawValue { used += 1 }
                memory.transcript.add(.tool, "\(fn["name"] ?? "?") \(fn["arguments"] ?? "")")
                let result = await tools.run(fn["name"] as? String ?? "", Self.arguments(fn["arguments"]))
                memory.transcript.add(.result, result.text)
                messages.append(["role": "tool", "tool_call_id": call["id"] as? String ?? "", "content": result.text])
                if let blocker = tools.blocker {
                    history.add(task: task, steps: [["role": "assistant", "content": blocker]])
                    return blocker
                }
                if let img = result.image { images.append(img) }
            }
            if !images.isEmpty {
                Self.dropOldScreenshots(&messages, keeping: K.Agent.maxScreenshots - 1)
                messages.append(["role": "user", "content": [["type": "text", "text": "Screenshot you asked for. Context only; continue with the user's request."]] + images])
            }
        }
        let reply = try await wrapUp(messages, llm: llm, tools: schemas, limit: s.maxSteps)
        // Kept in the chat, so "continue" picks up from here.
        history.add(task: task, steps: Array(messages[start...]) + [["role": "assistant", "content": reply]])
        return reply
    }

    /// At the limit, says what is done and what is left.
    private func wrapUp(_ messages: [JSON], llm: LLMClient, tools: [JSON], limit: Int) async throws -> String {
        let ask = "You used all \(limit) actions for this request. Call no more tools. In one short line, in the user's language, "
            + "say what is done and what is left, and that they can say \"continue\"."
        let msg = try await llm.chat(messages + [["role": "user", "content": ask]], tools: tools)
        let text = (msg["content"] as? String)?.trimmed ?? ""
        return text.isEmpty ? "Stopped after \(limit) actions. Say \"continue\" and I'll go on." : Prompt.cleanReply(text)
    }

    private static func dropOldScreenshots(_ messages: inout [JSON], keeping: Int) {
        let shots = messages.indices.filter { messages[$0]["role"] as? String == "user" && messages[$0]["content"] is [JSON] }
        for i in shots.dropLast(keeping) { messages[i]["content"] = "An older screenshot was here. Take a new one if you need it." }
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
