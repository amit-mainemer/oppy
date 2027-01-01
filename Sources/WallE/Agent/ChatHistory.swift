import Foundation

/// The live conversation, so "open it" or a correction makes sense. Kept in RAM only.
struct ChatHistory {
    private var exchanges: [[JSON]] = []
    private var last = Date.distantPast

    var messages: [JSON] { exchanges.flatMap { $0 } }

    mutating func clear() { exchanges = [] }

    mutating func expire(now: Date = Date()) {
        if now.timeIntervalSince(last) > K.Memory.chatMinutes * 60 { clear() }
    }

    /// `steps` are the assistant and tool messages of one finished request.
    mutating func add(task: String, steps: [JSON], now: Date = Date()) {
        let kept = steps.compactMap { step -> JSON? in
            // Old screenshots are costly and no longer true.
            guard step["role"] as? String != "user" else { return nil }
            var s = step
            if s["role"] as? String == "tool", let text = s["content"] as? String {
                s["content"] = text.clipped(K.Memory.maxChatToolChars)
            }
            return s
        }
        exchanges.append([["role": "user", "content": task]] + kept)
        if exchanges.count > K.Memory.maxChatExchanges { exchanges.removeFirst() }
        last = now
    }
}
