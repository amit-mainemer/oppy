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
        case .localWhisper: return "On this Mac (whisper.cpp)"
        case .endpoint: return "Online service or custom server"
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

enum EditorApp: String, CaseIterable, Identifiable {
    case auto, vscode, cursor, windsurf, xcode
    var id: String { rawValue }
    var label: String {
        switch self {
        case .auto: return "Automatic"
        case .vscode: return "VS Code"
        case .cursor: return "Cursor"
        case .windsurf: return "Windsurf"
        case .xcode: return "Xcode"
        }
    }
    var bundleID: String? {
        switch self {
        case .auto: return nil
        case .vscode: return "com.microsoft.VSCode"
        case .cursor: return "com.todesktop.230313mzl4w4u92"
        case .windsurf: return "com.exafunction.windsurf"
        case .xcode: return "com.apple.dt.Xcode"
        }
    }
    /// Command-line launcher inside VS Code style bundles.
    var cli: String? {
        switch self {
        case .vscode: return "code"
        case .cursor: return "cursor"
        case .windsurf: return "windsurf"
        case .auto, .xcode: return nil
        }
    }
}

struct ServicePreset: Identifiable, Equatable {
    let name: String
    let url: String
    let model: String
    var keyPage: String? = nil
    var id: String { name }
}

struct FreeModel {
    let title: String
    let service: String
    let model: String
}

struct ToolResult {
    var text: String
    var image: JSON? = nil
}

struct OppyError: LocalizedError {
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
    var isLocalURL: Bool { ["localhost", "127.0.0.1"].contains(URL(string: self)?.host ?? "") }
    func clipped(_ max: Int) -> String { count > max ? String(prefix(max)) + "…" : self }
}
