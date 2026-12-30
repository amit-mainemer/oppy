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

    func chat(_ messages: [JSON], tools: [JSON]? = nil) async throws -> JSON {
        guard let url = URL(string: baseURL.trimmed.noTrailingSlash + "/chat/completions") else {
            throw WallEError("Bad LLM base URL.")
        }
        var body: JSON = ["model": model, "messages": messages]
        if let tools, !tools.isEmpty {
            body["tools"] = tools
            body["tool_choice"] = "auto"
        }
        var req = URLRequest(url: url, timeoutInterval: K.Agent.requestTimeout)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty { req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            throw WallEError("LLM \(code): \(Self.errorText(data).clipped(140))")
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? JSON,
              let choices = json["choices"] as? [JSON],
              let message = choices.first?["message"] as? JSON else {
            throw WallEError("LLM returned an unexpected response.")
        }
        return message
    }

    func ping() async throws -> String {
        let msg = try await chat([["role": "user", "content": "Reply with exactly: OK"]])
        return (msg["content"] as? String)?.trimmed ?? "(empty)"
    }

    private static func errorText(_ data: Data) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? JSON,
           let err = json["error"] as? JSON, let msg = err["message"] as? String { return msg }
        return String(decoding: data, as: UTF8.self)
    }
}
