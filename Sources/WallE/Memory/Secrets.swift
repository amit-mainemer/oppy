import Foundation

enum Secrets {
    private static let patterns = [
        #"\b(sk|pk|rk|gsk|xox[abpr])[-_][A-Za-z0-9_\-]{12,}"#,
        #"\bgh[pousr]_[A-Za-z0-9]{20,}"#, #"\bgithub_pat_\w{20,}"#, #"\bAKIA[0-9A-Z]{16}\b"#,
        #"\bAIza[\w\-]{30,}"#, #"\beyJ[\w\-]+\.[\w\-]+\.[\w\-]+"#, #"(?i)\bbearer\s+[\w\-.]{12,}"#,
        #"(?i)\b(password|passcode|api[ _-]?key|secret|token)\b\s*(is|=|:)\s*\S+"#,
        #"(סיסמה|סיסמא|קוד סודי)(\s+\S+)?\s*(היא|הוא|:|=)\s*\S+"#,
        #"\b(?:\d[ -]?){13,19}\b"#,
    ]

    static func redact(_ text: String) -> String {
        patterns.reduce(text) {
            $0.replacingOccurrences(of: $1, with: "[redacted]", options: .regularExpression)
        }
    }

    static func found(in text: String) -> Bool { redact(text) != text }
}
