import AppKit

@MainActor
final class ToolRunner {
    private weak var ui: AgentUI?
    private var policy: ConfirmPolicy { AppSettings.shared.confirmPolicy }

    init(ui: AgentUI) { self.ui = ui }

    func run(_ name: String, _ args: JSON) async -> ToolResult {
        guard let tool = ToolName(rawValue: name) else { return ToolResult(text: "Unknown tool: \(name)") }
        do {
            return try await execute(tool, args)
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
            let r = await Shell.run("/usr/bin/open", ["-a", app])
            return ToolResult(text: r.code == 0 ? "Opened \(app)." : r.summary)

        case .openURL:
            var raw = try a.string("url")
            if !raw.contains("://") { raw = "https://" + raw }
            guard let url = URL(string: raw) else { throw WallEError("Invalid URL.") }
            ui?.status("Opening \(url.host ?? raw)…")
            return ToolResult(text: NSWorkspace.shared.open(url) ? "Opened \(raw)." : "Failed to open \(raw).")

        case .typeText:
            try requireAccessibility()
            let text = try a.string("text")
            ui?.status("Typing…")
            await Keyboard.type(text)
            return ToolResult(text: "Typed \(text.count) characters.")

        case .pressKeys:
            try requireAccessibility()
            let keys = try a.string("keys")
            ui?.status("Pressing \(keys)")
            try await Keyboard.press(keys)
            return ToolResult(text: "Pressed \(keys).")

        case .click:
            try requireAccessibility()
            guard let x = a.double("x"), let y = a.double("y") else { throw WallEError("Missing x/y.") }
            ui?.status("Clicking…")
            await Mouse.click(Screen.toDisplay(x: x, y: y), double: a.bool("double"), right: a.bool("right"))
            return ToolResult(text: "Clicked at \(Int(x)),\(Int(y)).")

        case .scroll:
            try requireAccessibility()
            Mouse.scroll(lines: Int32(a.double("lines") ?? -5))
            return ToolResult(text: "Scrolled.")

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
        }
    }

    private func gate(_ action: String, risky: Bool) async throws {
        guard Risk.needsConfirm(risky, policy: policy) else { return }
        guard let ui, await ui.confirm(action) else { throw WallEError("User denied this action.") }
    }

    private func requireAccessibility() throws {
        guard Permissions.accessibility else {
            Permissions.promptAccessibility()
            throw WallEError("Accessibility permission needed for keyboard and mouse control.")
        }
    }
}

private extension Dictionary where Key == String, Value == Any {
    func string(_ key: String) throws -> String {
        guard let v = self[key] as? String, !v.isEmpty else { throw WallEError("Missing \(key).") }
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
