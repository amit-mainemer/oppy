import Foundation

@MainActor
enum Transcriber {
    static func transcribe(_ wav: Data) async throws -> String {
        let s = AppSettings.shared
        var fields = ["response_format": "json", "temperature": "0", "prompt": K.Whisper.vocabulary]
        if !s.sttLanguage.isEmpty { fields["language"] = s.sttLanguage }
        let raw: String
        switch s.sttEngine {
        case .localWhisper:
            // whisper-server assumes English when no language is sent.
            if s.sttLanguage.isEmpty { fields["language"] = "auto" }
            let base = try await WhisperServer.shared.ensureRunning()
            let url = base.appendingPathComponent("inference")
            fields["response_format"] = "verbose_json"
            var reply = try await upload(url, fields: fields, wav: wav, key: "")
            // Accents can be mistaken for a language the user doesn't speak; retry with one they do.
            if let code = betterLanguage(reply, spoken: spokenLanguages), s.sttLanguage.isEmpty {
                fields["language"] = code
                reply = try await upload(url, fields: fields, wav: wav, key: "")
            }
            raw = reply["text"] as? String ?? ""
        case .endpoint:
            guard let url = URL(string: s.sttURL) else { throw WallEError("Bad transcription URL.") }
            fields["model"] = s.sttModel
            raw = try await upload(url, fields: fields, wav: wav, key: s.sttKey)["text"] as? String ?? ""
        }
        return clean(raw)
    }

    /// Sends a second of silence to check the engine, URL and key.
    static func ping() async throws {
        let silence = [Int16](repeating: 0, count: Int(K.Audio.sampleRate))
        _ = try await transcribe(WavEncoder.encode(silence, sampleRate: Int(K.Audio.sampleRate)))
    }

    private static var spokenLanguages: [String] {
        Locale.preferredLanguages.compactMap { Locale(identifier: $0).language.languageCode?.identifier(.alpha2) }
    }

    /// The likeliest language the user speaks, or nil when the detected one is fine.
    static func betterLanguage(_ reply: JSON, spoken: [String]) -> String? {
        guard let odds = reply["language_probabilities"] as? [String: Double], !spoken.isEmpty,
              let top = odds.max(by: { $0.value < $1.value })?.key, !spoken.contains(top) else { return nil }
        return spoken.max { odds[$0] ?? 0 < odds[$1] ?? 0 }
    }

    private static func upload(_ url: URL, fields: [String: String], wav: Data, key: String) async throws -> JSON {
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
        if let json = try? JSONSerialization.jsonObject(with: data) as? JSON, json["text"] is String {
            return json
        }
        return ["text": text]
    }

    static func clean(_ text: String) -> String {
        let noTags = text.replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression)
            // Whisper starts lines with "-" when it thinks it hears a dialogue.
            .replacingOccurrences(of: #"(?m)^\s*-\s+"#, with: "", options: .regularExpression).trimmed
        let onlyNoise = noTags.range(of: #"^\([^)]*\)$"#, options: .regularExpression) != nil
        return onlyNoise ? "" : noTags
    }
}
