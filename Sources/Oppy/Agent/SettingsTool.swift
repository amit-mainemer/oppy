import AppKit

/// Lets Oppy read and change his own settings. Keys and service URLs are left out on purpose.
@MainActor
enum SettingsTool {
    struct Option {
        let name: String
        let about: String
        let get: () -> String
        let set: (String) throws -> Void
        /// True when this value weakens safety or privacy, or can cost money.
        var risky: (String) -> Bool = { _ in false }
    }

    static func list() -> String {
        options.map { "\($0.name) = \($0.get()) (\($0.about))" }.joined(separator: "\n")
            + "\nAPI keys and service URLs can only be changed by the user in the Settings window."
    }

    static func option(_ name: String) throws -> Option {
        guard let o = options.first(where: { $0.name == name.lowercased() }) else {
            throw OppyError("No setting \"\(name)\". Available: \(options.map(\.name).joined(separator: ", ")).")
        }
        return o
    }

    static func openWindow() { (NSApp?.delegate as? AppDelegate)?.openSettings() }

    private static var options: [Option] {
        let s = AppSettings.shared
        return [
            toggle("wake_word", "listen for \"Hey Oppy\"; when off, only the hotkey or a click wakes him", s, \.wakeEnabled),
            toggle("keep_listening", "keep listening after each reply", s, \.keepListening),
            toggle("sounds", "robot chirps", s, \.soundsEnabled),
            toggle("memory", "remember conversations and facts", s, \.memoryEnabled),
            toggle("see_screen", "may take screenshots when needed", s, \.sendScreenshots, riskyOn: true),
            number("robot_size", "0.6 to 1.6", s, \.robotScale, 0.6...1.6),
            number("silence_seconds", "pause that ends a command, 0.6 to 3", s, \.silenceSeconds, 0.6...3),
            Option(name: "max_steps", about: "most tool calls per request, 3 to 60", get: { "\(s.maxSteps)" },
                   set: { s.maxSteps = Int(try parse($0, 3...60)) }),
            choice("confirm_actions", "when to ask before acting", s, \.confirmPolicy) { $0 != ConfirmPolicy.always.rawValue },
            choice("talk_hotkey", "shortcut to start talking", s, \.hotkey),
            choice("code_editor", "editor for open_in_editor", s, \.editor),
            choice("speech_engine", "localWhisper runs on this Mac, endpoint sends audio to an online service", s, \.sttEngine) {
                $0 == STTEngine.endpoint.rawValue
            },
            Option(name: "speech_language", about: "auto, or one of: " + languages.joined(separator: ", "),
                   get: { s.sttLanguage.isEmpty ? "auto" : s.sttLanguage },
                   set: { v in
                       guard v == "auto" || languages.contains(v) else { throw OppyError("Use auto or: \(languages.joined(separator: ", ")).") }
                       s.sttLanguage = v == "auto" ? "" : v
                   }),
            Option(name: "ai_model", about: "model id at the current AI service; a wrong id stops Oppy from working",
                   get: { s.llmModel }, set: { s.llmModel = $0 }, risky: { _ in true }),
            Option(name: "open_at_login", about: "on or off", get: { LoginItem.isEnabled ? "on" : "off" },
                   set: { try LoginItem.set(try flag($0)) }),
        ]
    }

    private static var languages: [String] { K.Presets.languages.map(\.code).filter { !$0.isEmpty } }

    private static func toggle(_ name: String, _ about: String, _ s: AppSettings,
                               _ key: ReferenceWritableKeyPath<AppSettings, Bool>, riskyOn: Bool = false) -> Option {
        Option(name: name, about: "on or off: \(about)", get: { s[keyPath: key] ? "on" : "off" },
               set: { s[keyPath: key] = try flag($0) }, risky: { riskyOn && (try? flag($0)) == true })
    }

    private static func number(_ name: String, _ about: String, _ s: AppSettings,
                               _ key: ReferenceWritableKeyPath<AppSettings, Double>, _ range: ClosedRange<Double>) -> Option {
        Option(name: name, about: about, get: { String(format: "%.1f", s[keyPath: key]) },
               set: { s[keyPath: key] = try parse($0, range) })
    }

    private static func choice<T: RawRepresentable & CaseIterable>(
        _ name: String, _ about: String, _ s: AppSettings, _ key: ReferenceWritableKeyPath<AppSettings, T>,
        risky: @escaping (String) -> Bool = { _ in false }
    ) -> Option where T.RawValue == String {
        let all = T.allCases.map(\.rawValue).joined(separator: ", ")
        return Option(name: name, about: "\(about); one of: \(all)", get: { s[keyPath: key].rawValue },
                      set: { v in
                          guard let value = T(rawValue: v) else { throw OppyError("Use one of: \(all).") }
                          s[keyPath: key] = value
                      }, risky: risky)
    }

    private static func flag(_ v: String) throws -> Bool {
        switch v.lowercased() {
        case "on", "true", "yes", "1": return true
        case "off", "false", "no", "0": return false
        default: throw OppyError("Use on or off.")
        }
    }

    private static func parse(_ v: String, _ range: ClosedRange<Double>) throws -> Double {
        guard let n = Double(v), range.contains(n) else {
            throw OppyError("Use a number from \(range.lowerBound) to \(range.upperBound).")
        }
        return n
    }
}
