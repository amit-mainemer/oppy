import Foundation

@MainActor
enum Transcriber {
    static func transcribe(_ wav: Data) async throws -> String {
        let s = AppSettings.shared
        var fields = ["response_format": "json", "temperature": "0"]
        if !s.sttLanguage.isEmpty { fields["language"] = s.sttLanguage }
        let raw: String
        switch s.sttEngine {
        case .localWhisper:
            let base = try await WhisperServer.shared.ensureRunning()
            raw = try await upload(base.appendingPathComponent("inference"), fields: fields, wav: wav, key: "")
        case .endpoint:
            guard let url = URL(string: s.sttURL) else { throw WallEError("Bad transcription URL.") }
            fields["model"] = s.sttModel
            raw = try await upload(url, fields: fields, wav: wav, key: s.sttKey)
        }
        return clean(raw)
    }

    private static func upload(_ url: URL, fields: [String: String], wav: Data, key: String) async throws -> String {
        let boundary = "walle-\(UUID().uuidString)"
        var body = Data()
        func line(_ s: String) { body.append(Data((s + "\r\n").utf8)) }
        for (k, v) in fields {
            line("--\(boundary)")
            line("Content-Disposition: form-data; name=\"\(k)\"")
            line("")
            line(v)
        }
        line("--\(boundary)")
        line("Content-Disposition: form-data; name=\"file\"; filename=\"audio.wav\"")
        line("Content-Type: audio/wav")
        line("")
        body.append(wav)
        line("")
        line("--\(boundary)--")

        var req = URLRequest(url: url, timeoutInterval: 60)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        if !key.isEmpty { req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        let (data, resp) = try await URLSession.shared.upload(for: req, from: body)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let text = String(data: data, encoding: .utf8) ?? ""
        guard (200..<300).contains(code) else { throw WallEError("STT \(code): \(text.clipped(120))") }
        if let json = try? JSONSerialization.jsonObject(with: data) as? JSON, let t = json["text"] as? String {
            return t
        }
        return text
    }

    private static func clean(_ text: String) -> String {
        let noTags = text.replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression).trimmed
        let onlyNoise = noTags.range(of: #"^\([^)]*\)$"#, options: .regularExpression) != nil
        return onlyNoise ? "" : noTags
    }
}
