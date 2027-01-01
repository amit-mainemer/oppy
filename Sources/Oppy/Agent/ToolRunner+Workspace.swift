import Foundation

/// Files, tables, editor, browser and memory tools.
extension ToolRunner {
    func workspace(_ tool: ToolName, _ a: JSON) async throws -> ToolResult {
        switch tool {
        case .readFile:
            let url = Files.url(try a.string("path"))
            try await gate("Read \(url.path)", risky: Risk.isSensitive(url))
            ui?.status("Reading \(url.lastPathComponent)…")
            return ToolResult(text: try Files.read(url, from: Int(a.double("start_line") ?? 1),
                                                   count: Int(a.double("max_lines") ?? Double(K.Files.maxReadLines))))

        case .writeFile:
            let url = Files.url(try a.string("path"))
            guard let content = a["content"] as? String else { throw OppyError("Missing content.") }
            let exists = Files.exists(url)
            try await gate("\(exists ? "Overwrite" : "Create") \(url.path)", risky: exists || Risk.isSensitive(url))
            ui?.status("Writing \(url.lastPathComponent)…")
            try Files.write(content, to: url)
            return ToolResult(text: "Wrote \(url.path).")

        case .editFile:
            let url = Files.url(try a.string("path"))
            let old = try a.string("old_text")
            guard let new = a["new_text"] as? String else { throw OppyError("Missing new_text.") }
            try await gate("Edit \(url.path)\n- \(old.clipped(120))\n+ \(new.clipped(120))", risky: Risk.isSensitive(url))
            ui?.status("Editing \(url.lastPathComponent)…")
            try Files.edit(url, old: old, new: new)
            return ToolResult(text: "Edited \(url.path).")

        case .searchFiles:
            let query = try a.string("query")
            let dir = Files.url(try a.string("folder"))
            try await gate("Search \(dir.path)", risky: Risk.isSensitive(dir))
            ui?.status("Searching for \(query.clipped(40))…")
            return ToolResult(text: await Files.search(query, in: dir, names: a.bool("names_only")))

        case .spotlight:
            let query = try a.string("query")
            ui?.status("Searching Spotlight for \(query.clipped(40))…")
            return ToolResult(text: await Spotlight.find(query, contents: a.bool("contents")))

        case .openSpotlight:
            try requireAccessibility()
            guard let query = a["query"] as? String else {
                throw OppyError("Missing query. Pass the words to type, or an empty string if there are none.")
            }
            ui?.status(query.isEmpty ? "Opening Spotlight…" : "Searching Spotlight for \(query.clipped(40))…")
            return ToolResult(text: try await Spotlight.show(query.trimmed, openResult: a.bool("open_result")))

        case .writeInApp:
            try requireAccessibility()
            let app = try a.string("app")
            ui?.status("Writing in \(app)…")
            return ToolResult(text: try await TextInput.write(try a.string("text"), app: app, submit: a.bool("submit")))

        case .makeTable:
            let rows = (a["rows"] as? [[Any]] ?? []).map { $0.map { $0 is NSNull ? "" : "\($0)" } }
            guard !rows.isEmpty else { throw OppyError("Missing rows. Include at least a header row.") }
            let folder = Files.url(a["folder"] as? String ?? "~/Documents")
            let name = try a.string("name")
            try await gate("Create table \(name) in \(folder.path)", risky: Risk.isSensitive(folder))
            ui?.status("Creating \(name)…")
            // Excel needs a BOM to show Hebrew correctly.
            let file = try Files.writeCSV(rows, name: name, folder: folder, bom: Apps.hasExcel)
            let app = try await Apps.openSpreadsheet(file)
            return ToolResult(text: "Saved \(file.path) and opened it in \(app).")

        case .openInEditor:
            let url = Files.url(try a.string("path"))
            guard Files.exists(url) else { throw OppyError("No such path: \(url.path)") }
            ui?.status("Opening \(url.lastPathComponent)…")
            let app = try await Apps.openEditor(url, line: a.double("line").map { Int($0) },
                                                preferred: AppSettings.shared.editor)
            return ToolResult(text: "Opened \(url.path) in \(app).")

        case .readBrowser:
            ui?.status("Reading the page…")
            return ToolResult(text: try await Browser.readPage())

        case .searchWeb:
            let query = try a.string("query")
            ui?.status("Searching the web for \(query.clipped(40))…")
            return ToolResult(text: try await Web.search(query))

        case .readWeb:
            let url = try a.string("url")
            ui?.status("Reading \(URL(string: url)?.host ?? "the page")…")
            return ToolResult(text: try await Web.read(url, from: Int(a.double("start") ?? 0)))

        case .plan:
            try plan.update(a["steps"])
            if let progress = plan.progress { ui?.status(progress) }
            return ToolResult(text: plan.open.isEmpty ? "All steps are closed. Check the result, then reply." : "Plan saved, \(plan.open.count) open. Do the next step.")

        case .oppySettings:
            switch a["action"] as? String {
            case "open":
                SettingsTool.openWindow()
                return ToolResult(text: "The Settings window is open.")
            case "set":
                let option = try SettingsTool.option(try a.string("name")), value = try a.string("value")
                let before = option.get()
                try await gate("Change Oppy setting \(option.name) from \(before) to \(value)", risky: option.risky(value))
                ui?.status("Changing \(option.name)…")
                try option.set(value)
                return ToolResult(text: "\(option.name) was \(before) and is now \(option.get()).")
            default:
                return ToolResult(text: SettingsTool.list())
            }

        case .remember:
            try requireMemory()
            ui?.status("Remembering…")
            let fact = try memory.remember(try a.string("fact"), replacing: a["replace_id"] as? String)
            return ToolResult(text: "Remembered as [\(fact.id)].")

        case .forget:
            try requireMemory()
            let id = try a.string("id")
            ui?.status("Forgetting…")
            if id == "today" {
                memory.clearToday()
                return ToolResult(text: "Cleared today's conversation.")
            }
            return ToolResult(text: memory.forget(id) ? "Forgotten." : "No such fact.")

        default:
            throw OppyError("Unsupported tool: \(tool.rawValue)")
        }
    }

    /// Short trace for daily memory. Typed text and file contents are left out on purpose.
    static func summary(_ tool: ToolName, _ a: JSON) -> String? {
        func arg(_ key: String) -> String { (a[key] as? String ?? "").clipped(120) }
        switch tool {
        case .runShell: return "ran `\(arg("command"))`"
        case .runAppleScript: return "ran AppleScript"
        case .openApp: return "opened \(arg("name"))"
        case .openURL: return "opened \(arg("url"))"
        case .typeText: return "typed text"
        case .readFile: return "read \(arg("path"))"
        case .writeFile: return "wrote \(arg("path"))"
        case .editFile: return "edited \(arg("path"))"
        case .searchFiles: return "searched \(arg("folder")) for \(arg("query"))"
        case .spotlight: return "searched Spotlight for \(arg("query"))"
        case .openSpotlight: return arg("query").isEmpty ? "opened Spotlight, empty" : "typed \(arg("query")) in Spotlight"
        case .writeInApp: return "wrote text in \(arg("app"))"
        case .makeTable: return "created table \(arg("name"))"
        case .openInEditor: return "opened \(arg("path")) in editor"
        case .oppySettings: return a["action"] as? String == "set" ? "set \(arg("name")) to \(arg("value"))" : nil
        case .readBrowser: return "read the browser page"
        case .searchWeb: return "searched the web for \(arg("query"))"
        case .readWeb: return "read \(arg("url"))"
        default: return nil
        }
    }

    private func requireMemory() throws {
        guard AppSettings.shared.memoryEnabled else { throw OppyError("Memory is turned off in Settings.") }
    }
}
