import Foundation

enum ToolName: String, CaseIterable {
    case runShell = "run_shell"
    case runAppleScript = "run_applescript"
    case openApp = "open_app"
    case openURL = "open_url"
    case typeText = "type_text"
    case pressKeys = "press_keys"
    case click
    case scroll
    case screenshot
    case clipboard
    case wait
}

enum ToolSchemas {
    private static func str(_ desc: String) -> JSON { ["type": "string", "description": desc] }
    private static func num(_ desc: String) -> JSON { ["type": "number", "description": desc] }
    private static func bool(_ desc: String) -> JSON { ["type": "boolean", "description": desc] }

    private static func fn(_ name: ToolName, _ desc: String, _ props: JSON = [:], _ required: [String] = []) -> JSON {
        ["type": "function",
         "function": ["name": name.rawValue, "description": desc,
                      "parameters": ["type": "object", "properties": props, "required": required]]]
    }

    static let all: [JSON] = [
        fn(.runShell, "Run a zsh command in the user's home directory. Returns exit code and output.",
           ["command": str("Shell command"), "timeout_seconds": num("Optional timeout, default 60")], ["command"]),
        fn(.runAppleScript, "Run AppleScript via osascript to control apps.",
           ["script": str("AppleScript source")], ["script"]),
        fn(.openApp, "Open or focus an application by name.",
           ["name": str("App name, e.g. Safari")], ["name"]),
        fn(.openURL, "Open a URL in the default browser or handler.",
           ["url": str("URL to open")], ["url"]),
        fn(.typeText, "Type text into the focused app. Newlines press Return.",
           ["text": str("Text to type")], ["text"]),
        fn(.pressKeys, "Press key combos, e.g. 'cmd+t' or 'cmd+l, return'.",
           ["keys": str("Comma-separated combos")], ["keys"]),
        fn(.click, "Click at screenshot pixel coordinates.",
           ["x": num("X in screenshot pixels"), "y": num("Y in screenshot pixels"),
            "double": bool("Double click"), "right": bool("Right click")], ["x", "y"]),
        fn(.scroll, "Scroll the frontmost view. Negative scrolls down.",
           ["lines": num("Lines to scroll")], ["lines"]),
        fn(.screenshot, "Capture the main screen to see what is visible."),
        fn(.clipboard, "Read or write the clipboard.",
           ["action": ["type": "string", "enum": ["get", "set"]], "text": str("Text for set")], ["action"]),
        fn(.wait, "Wait for UI to settle.", ["seconds": num("Seconds, max 10")], ["seconds"]),
    ]
}
