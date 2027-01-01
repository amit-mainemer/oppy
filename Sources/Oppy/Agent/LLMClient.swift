import Foundation

struct LLMClient {
    let baseURL: String
    let apiKey: String
    let model: String

    @MainActor
    static var current: LLMClient {
        let s = AppSettings.shared
        return LLMClient(baseURL: s.llmBaseURL, apiKey: s.llmKey, model: s.llmModel)
    }

    // Models that only accept tools here with reasoning turned off.
    @MainActor private static var withoutReasoning: Set<String> = []

    func chat(_ messages: [JSON], tools: [JSON]? = nil) async throws -> JSON {
        let usesTools = tools?.isEmpty == false
        let plain = await Self.withoutReasoning.contains(model)
        do {
            return try await send(messages, tools: tools, noReasoning: usesTools && plain)
        } catch let error as HTTPError where error.code == 400 && usesTools && !plain
                    && error.message.lowercased().contains("reasoning") {
            let reply = try await send(messages, tools: tools, noReasoning: true)
            await MainActor.run { _ = Self.withoutReasoning.insert(model) }
            return reply
        }
    }

    private struct HTTPError: LocalizedError {
        let code: Int
        let message: String
        var errorDescription: String? {
            code == 429 ? "The AI service's limit is reached. Try later, or pick another model in Settings. (\(message.clipped(80)))"
                : "LLM \(code): \(message.clipped(140))"
        }
    }

    private func send(_ messages: [JSON], tools: [JSON]?, noReasoning: Bool) async throws -> JSON {
        guard let url = URL(string: baseURL.trimmed.noTrailingSlash + "/chat/completions") else {
            throw OppyError("Bad LLM base URL.")
        }
        var body: JSON = ["model": model, "messages": messages]
        if let tools, !tools.isEmpty {
            body["tools"] = tools
            body["tool_choice"] = "auto"
        }
        if noReasoning { body["reasoning_effort"] = "none" }
        var req = URLRequest(url: url, timeoutInterval: K.Agent.requestTimeout)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty { req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            throw HTTPError(code: code, message: Self.errorText(data))
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? JSON,
              let choices = json["choices"] as? [JSON],
              let message = choices.first?["message"] as? JSON else {
            throw OppyError("LLM returned an unexpected response.")
        }
        if let usage = json["usage"] as? JSON {
            await MainActor.run { UsageMeter.shared.add(usage, model: model, local: baseURL.isLocalURL) }
        }
        return message
    }

    func ping() async throws -> String {
        let msg = try await chat([["role": "user", "content": "Reply with exactly: OK"]])
        return (msg["content"] as? String)?.trimmed ?? "(empty)"
    }

    private static func errorText(_ data: Data) -> String {
        let parsed = try? JSONSerialization.jsonObject(with: data)
        // Gemini wraps its errors in a list.
        if let json = parsed as? JSON ?? (parsed as? [JSON])?.first,
           let err = json["error"] as? JSON, let msg = err["message"] as? String { return msg }
        return String(decoding: data, as: UTF8.self)
    }
}
