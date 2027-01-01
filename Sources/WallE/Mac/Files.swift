import Foundation

enum Files {
    static func url(_ path: String) -> URL {
        let expanded = (path as NSString).expandingTildeInPath
        let full = expanded.hasPrefix("/") ? expanded : NSHomeDirectory() + "/" + expanded
        return URL(fileURLWithPath: full).standardizedFileURL
    }

    static func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    /// Numbered lines, so the model can refer to exact places.
    static func read(_ url: URL, from start: Int = 1, count: Int = K.Files.maxReadLines) throws -> String {
        let lines = try text(url).components(separatedBy: "\n")
        let first = max(1, start)
        guard first <= lines.count else { throw WallEError("File has only \(lines.count) lines.") }
        let last = min(lines.count, first + min(max(count, 1), K.Files.maxReadLines) - 1)
        var out = "", shown = first - 1
        for n in first...last {
            let line = "\(n)\t\(lines[n - 1])\n"
            if !out.isEmpty, out.count + line.count > K.Agent.maxToolOutput { break }
            out += line.clipped(K.Agent.maxToolOutput)
            shown = n
        }
        return out + (shown < lines.count ? "(lines \(first)-\(shown) of \(lines.count))" : "(end of file)")
    }

    static func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Write through symlinks instead of replacing them.
        try text.write(to: url.resolvingSymlinksInPath(), atomically: true, encoding: .utf8)
    }

    static func edit(_ url: URL, old: String, new: String) throws {
        let source = try text(url)
        let matches = source.components(separatedBy: old).count - 1
        guard matches > 0 else { throw WallEError("old_text not found. Read the file again.") }
        guard matches == 1 else { throw WallEError("old_text matches \(matches) places. Include more context.") }
        let mode = try FileManager.default.attributesOfItem(atPath: url.resolvingSymlinksInPath().path)[.posixPermissions]
        try write(source.replacingOccurrences(of: old, with: new), to: url)
        if let mode {
            try? FileManager.default.setAttributes([.posixPermissions: mode],
                                                   ofItemAtPath: url.resolvingSymlinksInPath().path)
        }
    }

    static func search(_ query: String, in dir: URL, names: Bool) async -> String {
        let r: Shell.Result
        if names {
            var args = [dir.path, "("]
            for (i, d) in K.Files.skippedDirs.enumerated() { args += (i == 0 ? [] : ["-o"]) + ["-name", d] }
            args += [")", "-prune", "-o", "-iname", "*\(query)*", "-print"]
            r = await Shell.run("/usr/bin/find", args, timeout: K.Files.searchTimeout)
        } else {
            let skips = K.Files.skippedDirs.map { "--exclude-dir=\($0)" }
            r = await Shell.run("/usr/bin/grep", ["-rnIiFs", "-m", "5"] + skips + ["-e", query, dir.path],
                                timeout: K.Files.searchTimeout)
        }
        let out = r.output.components(separatedBy: "\n")
            .filter { !$0.hasSuffix("Operation not permitted") && !$0.hasSuffix("Permission denied") }
            .map { $0.clipped(240) }.joined(separator: "\n").trimmed
        return out.isEmpty ? "No matches." : out.clipped(K.Agent.maxToolOutput)
    }

    /// Saves a new CSV and never overwrites: "plan.csv", "plan 2.csv", …
    static func writeCSV(_ rows: [[String]], name: String, folder: URL, bom: Bool) throws -> URL {
        let base = name.replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: #"\.csv$"#, with: "", options: [.regularExpression, .caseInsensitive])
        var target = folder.appendingPathComponent("\(base).csv"), n = 2
        while exists(target) {
            target = folder.appendingPathComponent("\(base) \(n).csv")
            n += 1
        }
        try write((bom ? "\u{FEFF}" : "") + csv(rows), to: target)
        return target
    }

    static func csv(_ rows: [[String]]) -> String {
        rows.map { row in
            row.map { cell in
                // Scalars, because "\r\n" is a single Character.
                let special = cell.unicodeScalars.contains { ",\"\n\r".unicodeScalars.contains($0) }
                return special ? "\"" + cell.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : cell
            }.joined(separator: ",")
        }.joined(separator: "\n") + "\n"
    }

    private static func text(_ url: URL) throws -> String {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else {
            throw WallEError("No such file: \(url.path)")
        }
        guard !isDir.boolValue else { throw WallEError("That's a folder. Use search_files or run_shell ls.") }
        let size = try FileManager.default.attributesOfItem(atPath: url.resolvingSymlinksInPath().path)[.size] as? Int ?? 0
        guard size <= K.Files.maxReadBytes else { throw WallEError("File too large (\(size / 1000) KB).") }
        guard let text = String(data: try Data(contentsOf: url), encoding: .utf8) else {
            throw WallEError("Not a UTF-8 text file.")
        }
        return text
    }
}
