import Foundation

/// Plain-text debug log of one day: what was heard, which tools ran and what they returned.
@MainActor
final class Transcript {
    enum Kind: String {
        case heard = "HEARD", request = "REQUEST", tool = "TOOL", result = "RESULT", reply = "REPLY", error = "ERROR"
    }

    private let dir: URL
    private let now: () -> Date

    init(root: URL, now: @escaping () -> Date) {
        dir = root.appendingPathComponent("transcripts", isDirectory: true)
        self.now = now
    }

    var file: URL { dir.appendingPathComponent("WallE \(MemoryStore.dayKey(now())).txt") }

    func add(_ kind: Kind, _ text: String) {
        guard AppSettings.shared.memoryEnabled else { return }
        let time = now().formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute().second())
        let body = Secrets.redact(text).trimmed.clipped(K.Memory.maxTranscriptChars)
            .replacingOccurrences(of: "\n", with: "\n                   ")
        let gap = kind == .heard ? "\n" : ""
        append("\(gap)\(time)  \(kind.rawValue.padding(toLength: 9, withPad: " ", startingAt: 0))\(body)\n")
    }

    /// Opens today's file in TextEdit. `earlier` fills it in when nothing was logged yet.
    func open(earlier: String) async {
        if !Files.exists(file) { append(earlier.isEmpty ? "Nothing yet today.\n" : earlier + "\n") }
        _ = await Shell.run("/usr/bin/open", ["-e", file.path])
    }

    func clearToday() { try? FileManager.default.removeItem(at: file) }
    func clearAll() { try? FileManager.default.removeItem(at: dir) }

    private func append(_ text: String) {
        let fm = FileManager.default
        if !fm.fileExists(atPath: file.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            prune()
            fm.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
        guard let handle = try? FileHandle(forWritingTo: file) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data(text.utf8))
    }

    private func prune() {
        let old = ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "txt" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        for url in old.dropLast(K.Memory.keepDays) { try? FileManager.default.removeItem(at: url) }
    }
}
