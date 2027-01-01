import AppKit

enum Apps {
    // Windows-world names, mapped to what may be installed here, best match first.
    private static let equivalents: [String: [String]] = [
        "excel": ["Microsoft Excel", "Numbers"],
        "microsoft excel": ["Microsoft Excel", "Numbers"],
        "word": ["Microsoft Word", "Pages", "TextEdit"],
        "microsoft word": ["Microsoft Word", "Pages", "TextEdit"],
        "powerpoint": ["Microsoft PowerPoint", "Keynote"],
        "microsoft powerpoint": ["Microsoft PowerPoint", "Keynote"],
        "outlook": ["Microsoft Outlook", "Mail"],
        "notepad": ["TextEdit"], "paint": ["Preview"], "file explorer": ["Finder"], "explorer": ["Finder"],
        "task manager": ["Activity Monitor"], "control panel": ["System Settings"], "settings": ["System Settings"],
        "cmd": ["Terminal"], "powershell": ["Terminal"],
        "chrome": ["Google Chrome"], "vscode": ["Visual Studio Code"], "vs code": ["Visual Studio Code"],
    ]

    static func candidates(_ name: String) -> [String] { equivalents[name.lowercased()] ?? [name] }

    /// Opens the first installed match and returns its name.
    static func open(_ name: String) async throws -> String {
        for app in candidates(name) where await Shell.run("/usr/bin/open", ["-a", app]).code == 0 { return app }
        if let path = await Spotlight.app(name), await Shell.run("/usr/bin/open", [path]).code == 0 {
            return URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        }
        throw WallEError("\(name) isn't installed.")
    }

    static func url(_ bundleID: String) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) }

    static var hasExcel: Bool { url("com.microsoft.Excel") != nil }

    static func openSpreadsheet(_ file: URL) async throws -> String {
        for app in candidates("excel") where await Shell.run("/usr/bin/open", ["-a", app, file.path]).code == 0 {
            return app
        }
        throw WallEError("Saved \(file.path), but no spreadsheet app is installed.")
    }

    static func openEditor(_ path: URL, line: Int?, preferred: EditorApp) async throws -> String {
        let order = [preferred] + EditorApp.allCases
        guard let (editor, app) = order.lazy.compactMap({ e in e.bundleID.flatMap(url).map { (e, $0) } }).first else {
            throw WallEError("No supported code editor is installed.")
        }
        let target = line.map { "\(path.path):\($0)" } ?? path.path
        let r: Shell.Result
        if let cli = editor.cli {
            r = await Shell.run(app.appendingPathComponent("Contents/Resources/app/bin/\(cli)").path, ["-g", target])
        } else if let line {
            r = await Shell.run("/usr/bin/xed", ["-l", "\(line)", path.path])
        } else {
            r = await Shell.run("/usr/bin/open", ["-a", app.path, path.path])
        }
        guard r.code == 0 else { throw WallEError(r.summary) }
        return editor.label
    }
}
