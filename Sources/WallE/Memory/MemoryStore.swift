import Foundation

/// Two layers: today's conversation (auto-expires) and lasting facts about the user.
@MainActor
final class MemoryStore: ObservableObject {
    static let shared = MemoryStore(root: defaultRoot)

    @Published private(set) var today: DayMemory
    @Published private(set) var facts: [Fact]

    let transcript: Transcript
    private let root: URL
    private let now: () -> Date
    private var factsURL: URL { root.appendingPathComponent("facts.json") }
    private var daysDir: URL { root.appendingPathComponent("days", isDirectory: true) }

    private static var defaultRoot: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("\(K.appName)/memory", isDirectory: true)
    }

    init(root: URL, now: @escaping () -> Date = Date.init) {
        self.root = root
        self.now = now
        transcript = Transcript(root: root, now: now)
        today = DayMemory(day: Self.dayKey(now()))
        facts = []
        try? FileManager.default.createDirectory(at: daysDir, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        facts = load(factsURL) ?? []
        today = load(dayURL(today.day)) ?? today
        prune()
    }

    // MARK: - Daily

    func record(user: String, reply: String, actions: [String]) {
        rollDay()
        let clip = { (s: String) in Secrets.redact(s).clipped(K.Memory.maxTurnChars) }
        today.turns.append(MemoryTurn(user: clip(user), reply: clip(reply),
                                      actions: actions.prefix(K.Memory.maxActions).map { Secrets.redact($0) },
                                      at: now()))
        if today.turns.count > K.Memory.hardMaxTurns {
            today.turns.removeFirst(today.turns.count - K.Memory.hardMaxTurns)
        }
        saveToday()
    }

    /// Older turns that should be folded into the summary, if the day got long.
    var turnsToCompact: [MemoryTurn] {
        guard today.turns.count > K.Memory.maxTurns else { return [] }
        return Array(today.turns.dropLast(K.Memory.keepTurnsAfterCompact))
    }

    func applySummary(_ summary: String, replacing turns: [MemoryTurn]) {
        // Skip if the day rolled or memory was cleared while the summary was being written.
        guard !summary.isEmpty, Array(today.turns.prefix(turns.count)) == turns else { return }
        today.summary = Secrets.redact(summary).clipped(K.Memory.maxSummaryChars)
        today.turns.removeFirst(turns.count)
        saveToday()
    }

    func clearToday() {
        today = DayMemory(day: Self.dayKey(now()))
        try? FileManager.default.removeItem(at: dayURL(today.day))
        transcript.clearToday()
    }

    // MARK: - Facts

    @discardableResult
    func remember(_ text: String, replacing id: String? = nil) throws -> Fact {
        let clean = text.trimmed.clipped(K.Memory.maxFactChars)
        guard !clean.isEmpty else { throw WallEError("Nothing to remember.") }
        guard !Secrets.found(in: clean) else { throw WallEError("Refused: never store passwords or keys.") }
        facts.removeAll { $0.id == id || $0.text.caseInsensitiveCompare(clean) == .orderedSame }
        let fact = Fact(id: String(UUID().uuidString.prefix(6)).lowercased(), text: clean, updated: now())
        facts.append(fact)
        if facts.count > K.Memory.maxFacts { facts.removeFirst(facts.count - K.Memory.maxFacts) }
        save(facts, to: factsURL)
        return fact
    }

    func forget(_ id: String) -> Bool {
        let before = facts.count
        facts.removeAll { $0.id == id }
        save(facts, to: factsURL)
        return facts.count < before
    }

    func replaceFacts(_ texts: [String], ifStill old: [Fact]) {
        guard facts == old, !texts.isEmpty, texts.count < old.count else { return }
        facts = []
        for t in texts { _ = try? remember(t) }
    }

    func clearAll() {
        facts = []
        save(facts, to: factsURL)
        for url in dayFiles { try? FileManager.default.removeItem(at: url) }
        clearToday()
        transcript.clearAll()
    }

    // MARK: - Prompt

    func context() -> String {
        rollDay()
        var parts: [String] = []
        if !facts.isEmpty {
            parts.append("Lasting facts and preferences:\n" + facts.map { "- [\($0.id)] \($0.text)" }.joined(separator: "\n"))
        }
        if let prev = previousDay {
            parts.append("Last active day (\(prev.day)):\n" + Self.describe(prev).clipped(K.Memory.maxPreviousDayChars))
        }
        if !today.isEmpty { parts.append("Earlier today:\n" + Self.describe(today)) }
        return parts.joined(separator: "\n\n")
    }

    static func describe(_ day: DayMemory) -> String {
        let log = day.turns.map { t in
            let did = t.actions.isEmpty ? "" : " | did: \(t.actions.joined(separator: "; "))"
            return "\(t.at.formatted(date: .omitted, time: .shortened)) user: \(t.user)\(did) | result: \(t.reply)"
        }
        return ([day.summary] + log).filter { !$0.isEmpty }.joined(separator: "\n")
    }

    // MARK: - Days and files

    /// The day starts at 4am, so a late-night chat still belongs to "today".
    static func dayKey(_ date: Date) -> String {
        let c = Calendar(identifier: .gregorian)
            .dateComponents([.year, .month, .day], from: date.addingTimeInterval(-Double(K.Memory.dayStartHour) * 3600))
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private func rollDay() {
        let key = Self.dayKey(now())
        guard key != today.day else { return }
        today = load(dayURL(key)) ?? DayMemory(day: key)
        prune()
    }

    private var previousDay: DayMemory? {
        dayFiles.last { Self.name($0) < today.day }.flatMap { load($0) }
    }

    private var dayFiles: [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: daysDir, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private static func name(_ url: URL) -> String { url.deletingPathExtension().lastPathComponent }

    private func prune() {
        let cutoff = Self.dayKey(now().addingTimeInterval(-Double(K.Memory.keepDays) * 86_400))
        for url in dayFiles where Self.name(url) < cutoff { try? FileManager.default.removeItem(at: url) }
    }

    private func dayURL(_ key: String) -> URL { daysDir.appendingPathComponent("\(key).json") }
    private func saveToday() { save(today, to: dayURL(today.day)) }

    private func load<T: Decodable>(_ url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let value = try? JSONDecoder().decode(T.self, from: data) { return value }
        // Keep an unreadable file aside instead of overwriting it.
        try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("bad"))
        return nil
    }

    private func save<T: Encodable>(_ value: T, to url: URL) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
