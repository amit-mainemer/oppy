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
    case readFile = "read_file"
    case writeFile = "write_file"
    case editFile = "edit_file"
    case searchFiles = "search_files"
    case spotlight
    case openSpotlight = "open_spotlight"
    case writeInApp = "write_in_app"
    case makeTable = "make_table"
    case openInEditor = "open_in_editor"
    case readBrowser = "read_browser"
    case searchWeb = "search_web"
    case readWeb = "read_web"
    case plan
    case oppySettings = "oppy_settings"
    case remember
    case forget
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

    static func all(memory: Bool, canSee: Bool = true) -> [JSON] {
        base + (canSee ? seeing : []) + workspace + (memory ? self.memory : [])
    }

    private static let base: [JSON] = [
        fn(.runShell, "Run a zsh command in the user's home directory and get its exit code and output. Use for facts about the Mac (disk, battery, network), file operations and developer commands. Not for opening apps or websites.",
           ["command": str("The complete command"), "timeout_seconds": num("Default 60, max 300")], ["command"]),
        fn(.runAppleScript, "Control a scriptable app (Finder, Mail, Calendar, Reminders, Notes, Music, Safari, System Events) and get the script's result. Return a value from the script to confirm what happened.",
           ["script": str("Complete AppleScript source")], ["script"]),
        fn(.openApp, "Open an app, or bring it to the front. Only opens it: types and searches nothing. Windows names like Excel are mapped to the installed Mac app.",
           ["name": str("App name, e.g. Safari")], ["name"]),
        fn(.openURL, "Open a web page in the default browser. To search the web, pass https://www.google.com/search?q=... with the user's words. Shows the page to the user and returns no content. To find something out yourself, use search_web and read_web.",
           ["url": str("Full URL, including the encoded search words for a search")], ["url"]),
        fn(.typeText, "Type text at the cursor in the app in front. Each line break presses Return. Only for a field that is already focused; otherwise use write_in_app, or open_spotlight for Spotlight.",
           ["text": str("Exact text to type")], ["text"]),
        fn(.pressKeys, "Press keyboard shortcuts in the app in front, e.g. 'cmd+t', or a sequence like 'cmd+l, return'. Presses keys only; it can't type words.",
           ["keys": str("Comma-separated combos")], ["keys"]),
        fn(.click, "Click a point seen in the latest screenshot. Call screenshot first; never guess coordinates. Returns a new screenshot taken after the click: check that it worked, and click again if it didn't.",
           ["x": num("X in that screenshot's pixels"), "y": num("Y in that screenshot's pixels"),
            "double": bool("Double click"), "right": bool("Right click")], ["x", "y"]),
        fn(.scroll, "Scroll the view under the mouse. Returns no content: use read_browser or screenshot to see the result.",
           ["lines": num("Negative scrolls down, positive up. About 10 is half a page")], ["lines"]),
        fn(.clipboard, "Read the clipboard ('get'), or replace it with text ('set').",
           ["action": ["type": "string", "enum": ["get", "set"]], "text": str("New clipboard text; needed for set")], ["action"]),
        fn(.wait, "Wait for a page or window to load before the next step.", ["seconds": num("Seconds, max 10")], ["seconds"]),
    ]

    private static let seeing: [JSON] = [
        fn(.screenshot, "Look at the main screen. Only when the request depends on what is visible, or before click. Not for questions about you or general knowledge."),
    ]

    private static let workspace: [JSON] = [
        fn(.readFile, "Read a text or code file, with line numbers.",
           ["path": str("File path, ~ allowed"), "start_line": num("First line, default 1"),
            "max_lines": num("Default \(K.Files.maxReadLines)")], ["path"]),
        fn(.writeFile, "Create a text file, or replace a whole file. To change part of an existing file, use edit_file.",
           ["path": str("File path"), "content": str("The full file content")], ["path", "content"]),
        fn(.editFile, "Replace one exact, unique piece of text in a file. Call read_file first.",
           ["path": str("File path"), "old_text": str("Exact current text, without line numbers"),
            "new_text": str("Replacement text")], ["path", "old_text", "new_text"]),
        fn(.searchFiles, "Search one known folder for text inside its files, or for names. For the whole Mac, use spotlight.",
           ["query": str("Plain text to find"), "folder": str("Folder path, as narrow as possible"),
            "names_only": bool("Match names instead of contents")], ["query", "folder"]),
        fn(.spotlight, "Silently search the whole Mac for files, folders and apps, and get their paths. Shows nothing on screen. If the user wants to see Spotlight, use open_spotlight.",
           ["query": str("Name or words to find"), "contents": bool("Also match text inside documents")], ["query"]),
        fn(.openSpotlight, "Open the Spotlight window on screen AND type the search into it, in one call. 'Open Spotlight with ChatGPT' and 'search Spotlight for ChatGPT' both mean query 'ChatGPT'. Never leave out words the user wants typed.",
           ["query": str("What to type in Spotlight. Empty string only if the user named nothing to search for"),
            "open_result": bool("Press Return to open the top result. Only if the user wants it opened")], ["query"]),
        fn(.writeInApp, "Open an app, find its main text box and put text in it, in one call. Use for a prompt in Claude or ChatGPT, a chat message, or a note. Write the full text the user wants, not a description of it.",
           ["app": str("App name, e.g. Claude"), "text": str("The complete text to write"),
            "submit": bool("true presses Return to send it. Only if the user asked to send, ask or submit")],
           ["app", "text", "submit"]),
        fn(.makeTable, "Create a spreadsheet file (CSV) and open it in the user's spreadsheet app.",
           ["name": str("File name without extension"),
            "rows": ["type": "array", "description": "Rows of cells; the first row is the header",
                     "items": ["type": "array", "items": ["type": "string"]]] as JSON,
            "folder": str("Default ~/Documents")], ["name", "rows"]),
        fn(.openInEditor, "Show a project folder or file in the user's code editor.",
           ["path": str("File or folder path"), "line": num("Line to jump to")], ["path"]),
        fn(.oppySettings, "Read or change Oppy's own settings: sounds, robot size, wake word, listening, language, hotkey, AI model and more. 'list' shows every setting with its current value and allowed values; call it before 'set' unless you know both. 'open' shows the Settings window, for API keys and anything not in the list.",
           ["action": ["type": "string", "enum": ["list", "set", "open"]], "name": str("Setting name from list; needed for set"),
            "value": str("New value, in the format shown by list; needed for set")], ["action"]),
        fn(.readBrowser, "Get the title, URL and text of the current browser tab. Use for the page the user is looking at."),
        fn(.searchWeb, "Search the web without opening a browser. Returns titles, addresses and short summaries. Then call read_web on the best results.",
           ["query": str("Search words, in the language most likely to have the answer")], ["query"]),
        fn(.readWeb, "Get the text of a web page without opening a browser.",
           ["url": str("Full URL"), "start": num("Character to continue from, when an earlier call said there is more")], ["url"]),
        fn(.plan, "Write or update your checklist for a request that needs three or more actions. Call it first with every step, then again as steps finish. Always send the whole list. You can't finish while a step is pending.",
           ["steps": ["type": "array", "items": ["type": "object", "required": ["step", "status"], "properties": [
               "step": str("Short, in the user's language"),
               "status": ["type": "string", "enum": TaskPlan.Status.allCases.map(\.rawValue)] as JSON] as JSON] as JSON] as JSON], ["steps"]),
    ]

    private static let memory: [JSON] = [
        fn(.remember, "Save one lasting fact or preference the user stated, for future days.",
           ["fact": str("One short sentence"), "replace_id": str("Id of an outdated fact to replace")], ["fact"]),
        fn(.forget, "Delete a saved fact, or today's conversation.",
           ["id": str("Fact id from memory, or 'today'")], ["id"]),
    ]
}
