import AppKit

@MainActor
final class ToolRunner {
    private(set) weak var ui: AgentUI?
    private(set) var actions: [String] = []
    /// Something only the user can fix; shown as is instead of letting the model paraphrase it.
    private(set) var blocker: String?
    var plan = TaskPlan()
    private var policy: ConfirmPolicy { AppSettings.shared.confirmPolicy }

    let memory: MemoryStore

    init(ui: AgentUI, memory: MemoryStore) {
        self.ui = ui
        self.memory = memory
    }

    func run(_ name: String, _ args: JSON) async -> ToolResult {
        guard let tool = ToolName(rawValue: name) else { return ToolResult(text: "Unknown tool: \(name)") }
        do {
            let result = try await execute(tool, args)
            // Table results carry the real saved path, which follow-ups need.
            if var done = tool == .makeTable ? result.text : Self.summary(tool, args) {
                let found = tool == .spotlight ? Spotlight.paths(result.text).prefix(K.Memory.maxFoundPaths) : []
                if !found.isEmpty { done += ", found \(found.joined(separator: ", "))" }
                actions.append(done)
            }
            return result
        } catch is CancellationError {
            return ToolResult(text: "Cancelled.")
        } catch {
            return ToolResult(text: "Error: \(error.localizedDescription)")
        }
    }

    private func execute(_ tool: ToolName, _ a: JSON) async throws -> ToolResult {
        switch tool {
        case .runShell:
            let cmd = try a.string("command")
            try await gate(cmd, risky: Risk.isRisky(shell: cmd))
            ui?.status("$ \(cmd.clipped(80))")
            let r = await Shell.zsh(cmd, timeout: a.double("timeout_seconds") ?? K.Agent.shellTimeout)
            return ToolResult(text: r.summary)

        case .runAppleScript:
            let script = try a.string("script")
            try await gate(script, risky: Risk.isRisky(appleScript: script))
            ui?.status("Running AppleScript…")
            return ToolResult(text: await Shell.run("/usr/bin/osascript", ["-e", script]).summary)

        case .openApp:
            let app = try a.string("name")
            ui?.status("Opening \(app)…")
            return ToolResult(text: "Opened \(try await Apps.open(app)). Nothing was typed or searched in it.")

        case .openURL:
            var raw = try a.string("url")
            if !raw.contains("://") { raw = "https://" + raw }
            guard let url = URL(string: raw) else { throw OppyError("Invalid URL.") }
            ui?.status("Opening \(url.host ?? raw)…")
            return ToolResult(text: NSWorkspace.shared.open(url) ? "Opened \(raw) in the browser. You have not seen the page yet." : "Failed to open \(raw).")

        case .typeText:
            try requireAccessibility()
            let text = try a.string("text")
            ui?.status("Typing…")
            try await Keyboard.type(text)
            return ToolResult(text: "Typed \(text.count) characters in \(Self.frontApp).")

        case .pressKeys:
            try requireAccessibility()
            let keys = try a.string("keys")
            ui?.status("Pressing \(keys)")
            try await Keyboard.press(keys)
            return ToolResult(text: "Pressed \(keys) in \(Self.frontApp). The effect was not checked.")

        case .click:
            try requireAccessibility()
            guard let x = a.double("x"), let y = a.double("y") else { throw OppyError("Missing x/y.") }
            ui?.status("Clicking…")
            await Mouse.click(Screen.toDisplay(x: x, y: y), double: a.bool("double"), right: a.bool("right"))
            let clicked = "Clicked at \(Int(x)),\(Int(y))."
            // Show what the click did, so success is seen and not assumed.
            try await Task.sleep(nanoseconds: K.Screen.afterClick)
            guard AppSettings.shared.sendScreenshots, let shot = try? await Screen.capture() else {
                return ToolResult(text: clicked + " The effect was not checked.")
            }
            return ToolResult(text: clicked + " The next message shows the screen after it. \(shot.caption)", image: shot.imagePart)

        case .scroll:
            try requireAccessibility()
            Mouse.scroll(lines: Int32(a.double("lines") ?? -5))
            return ToolResult(text: "Scrolled in \(Self.frontApp). You have not seen the new content yet.")

        case .screenshot:
            ui?.status("Looking at the screen…")
            let shot = try await Screen.capture()
            return ToolResult(text: shot.caption + " Attached in the next message.", image: shot.imagePart)

        case .clipboard:
            let pb = NSPasteboard.general
            if (a["action"] as? String) == "set" {
                pb.clearContents()
                pb.setString(try a.string("text"), forType: .string)
                return ToolResult(text: "Clipboard set.")
            }
            return ToolResult(text: (pb.string(forType: .string) ?? "").clipped(K.Agent.maxToolOutput))

        case .wait:
            let secs = min(max(a.double("seconds") ?? 1, 0), 10)
            try await Task.sleep(nanoseconds: UInt64(secs * 1_000_000_000))
            return ToolResult(text: "Waited \(secs)s.")

        default:
            return try await workspace(tool, a)
        }
    }

    private static var frontApp: String { NSWorkspace.shared.frontmostApplication?.localizedName ?? "the app in front" }

    func gate(_ action: String, risky: Bool) async throws {
        guard Risk.needsConfirm(risky, policy: policy) else { return }
        guard let ui, await ui.confirm(action) else { throw OppyError("User denied this action.") }
    }

    func requireAccessibility() throws {
        guard Permissions.accessibility else {
            Task { await Permissions.promptAccessibility(clearOld: false) }
            let message = "I need Accessibility: turn on Oppy in System Settings, then ask again."
            blocker = message
            throw OppyError(message)
        }
    }
}

extension Dictionary where Key == String, Value == Any {
    func string(_ key: String) throws -> String {
        guard let v = self[key] as? String, !v.isEmpty else { throw OppyError("Missing \(key).") }
        return v
    }

    func double(_ key: String) -> Double? {
        if let d = self[key] as? Double { return d }
        if let i = self[key] as? Int { return Double(i) }
        if let s = self[key] as? String { return Double(s) }
        return nil
    }

    func bool(_ key: String) -> Bool {
        if let b = self[key] as? Bool { return b }
        return (self[key] as? String) == "true"
    }
}
