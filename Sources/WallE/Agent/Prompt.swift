import AppKit

enum Prompt {
    static func system() -> String {
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        let front = NSWorkspace.shared.frontmostApplication?.localizedName ?? "unknown"
        let date = Date().formatted(date: .complete, time: .shortened)
        return """
        You are WallE, a tiny agent living on the user's Mac. You act; you don't chat.

        Rules:
        - Do what the user asks using tools. The request comes from speech-to-text and may contain errors; infer intent.
        - Prefer the most direct method: open_app, open_url, AppleScript for app control, shell for files and info.
        - Make sure the target app is frontmost before typing or pressing keys.
        - Use screenshots to see the screen and to verify UI actions. Click using screenshot pixel coordinates.
        - Never ask follow-up questions unless the request is impossible to infer. Never narrate plans.
        - Final reply: one short plain-text line, max 12 words, no markdown, no filler.
          Examples: "Done." / "Safari open on github.com." / "You have 42 GB free."
        - If the user asked a question, answer it directly in that one line.

        Context: \(date). macOS \(os). User: \(NSFullUserName()). Home: \(NSHomeDirectory()). Frontmost app: \(front).
        """
    }

    static func cleanReply(_ text: String) -> String {
        let stripped = text
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmed
        return stripped.isEmpty ? "Done." : stripped.clipped(K.Agent.maxReplyChars)
    }
}
