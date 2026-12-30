import Carbon
import Foundation

typealias JSON = [String: Any]

enum Mood: Equatable {
    case idle, listening, transcribing, thinking, working, asking, success, error

    var isBusy: Bool { [.transcribing, .thinking, .working, .asking].contains(self) }
    var wantsEscape: Bool { isBusy || self == .listening }
}

enum STTEngine: String, CaseIterable, Identifiable {
    case localWhisper, endpoint
    var id: String { rawValue }
    var label: String {
        switch self {
        case .localWhisper: return "Local whisper.cpp"
        case .endpoint: return "OpenAI-compatible endpoint"
        }
    }
}

enum ConfirmPolicy: String, CaseIterable, Identifiable {
    case risky, always, never
    var id: String { rawValue }
    var label: String {
        switch self {
        case .risky: return "Ask for risky actions"
        case .always: return "Always ask"
        case .never: return "Never ask"
        }
    }
}

enum HotkeyPreset: String, CaseIterable, Identifiable {
    case optSpace, ctrlSpace, ctrlOptSpace, optCmdSpace
    var id: String { rawValue }
    var label: String {
        switch self {
        case .optSpace: return "⌥ Space"
        case .ctrlSpace: return "⌃ Space"
        case .ctrlOptSpace: return "⌃⌥ Space"
        case .optCmdSpace: return "⌥⌘ Space"
        }
    }
    var modifiers: UInt32 {
        switch self {
        case .optSpace: return UInt32(optionKey)
        case .ctrlSpace: return UInt32(controlKey)
        case .ctrlOptSpace: return UInt32(controlKey | optionKey)
        case .optCmdSpace: return UInt32(optionKey | cmdKey)
        }
    }
    var typeModifiers: UInt32 { modifiers | UInt32(shiftKey) }
    var typeLabel: String { "⇧" + label }
    static let keyCode = UInt32(kVK_Space)
}

struct ToolResult {
    var text: String
    var image: JSON? = nil
}

struct WallEError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

@MainActor
protocol AgentUI: AnyObject {
    func thinking()
    func status(_ text: String)
    func confirm(_ action: String) async -> Bool
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var noTrailingSlash: String { hasSuffix("/") ? String(dropLast()) : self }
    func clipped(_ max: Int) -> String { count > max ? String(prefix(max)) + "…" : self }
}
