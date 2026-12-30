import Foundation

enum Risk {
    private static let shellPatterns = [
        #"\brm\s"#, #"\bsudo\b"#, #"\bmkfs"#, #"\bdd\s"#, #"\bshutdown\b"#, #"\breboot\b"#, #"\bhalt\b"#,
        #"\b(kill|killall|pkill)\b"#, #"\bdiskutil\s+(erase|partition|unmount|zero)"#,
        #"\bch(mod|own)\s+-R"#, #">\s*/dev/"#, #"(curl|wget)[^|]*\|\s*(ba|z)?sh"#,
        #"\bgit\s+push\b.*(-f\b|--force)"#, #"\bgit\s+(reset\s+--hard|clean\s+-\w*f)"#,
        #"\blaunchctl\b"#, #"\bdefaults\s+delete"#, #"\bcsrutil\b"#, #"\bsrm\b"#, #"\btruncate\b"#,
        #"\bmv\s.*\s/dev/null"#, #"\bcrontab\s+-r"#,
    ]

    private static let scriptPatterns = [
        #"\bdelete\b"#, #"empty\s+trash"#, #"\bshut\s*down\b"#, #"\brestart\b"#, #"\blog\s*out\b"#,
        #"\bsend\b"#,
    ]

    static func isRisky(shell command: String) -> Bool { matches(command, shellPatterns) }

    static func isRisky(appleScript script: String) -> Bool {
        matches(script, scriptPatterns) || (script.contains("do shell script") && isRisky(shell: script))
    }

    static func needsConfirm(_ risky: Bool, policy: ConfirmPolicy) -> Bool {
        switch policy {
        case .always: return true
        case .never: return false
        case .risky: return risky
        }
    }

    private static func matches(_ text: String, _ patterns: [String]) -> Bool {
        patterns.contains { text.range(of: $0, options: [.regularExpression, .caseInsensitive]) != nil }
    }
}
