import Foundation

/// Counts today's AI usage and estimates its cost. Stores numbers only, never content.
@MainActor
final class UsageMeter: ObservableObject {
    static let shared = UsageMeter(file: FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("\(K.appName)/usage.json"))

    struct Day: Codable, Equatable {
        var day: String
        var requests = 0
        var tokens = 0
        var dollars = 0.0
        /// Requests to models whose price isn't known.
        var unpriced = 0
    }

    @Published private(set) var today: Day
    private let file: URL
    private let now: () -> Date

    init(file: URL, now: @escaping () -> Date = Date.init) {
        self.file = file
        self.now = now
        let key = MemoryStore.dayKey(now())
        let saved = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Day.self, from: $0) }
        today = saved?.day == key ? saved! : Day(day: key)
    }

    func add(_ usage: JSON, model: String, local: Bool) {
        let input = usage["prompt_tokens"] as? Int ?? 0, output = usage["completion_tokens"] as? Int ?? 0
        let cached = (usage["prompt_tokens_details"] as? JSON)?["cached_tokens"] as? Int ?? 0
        var d = current
        d.requests += 1
        d.tokens += input + output
        if let p = K.Prices.perMillion[model.components(separatedBy: "/").last ?? model], !local {
            d.dollars += (Double(max(0, input - cached)) * p.input + Double(cached) * p.cached + Double(output) * p.output) / 1_000_000
        } else if !local, !model.hasSuffix(":free") {
            d.unpriced += 1
        }
        today = d
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(d).write(to: file, options: .atomic)
    }

    var label: String {
        let d = current
        guard d.requests > 0 else { return "Cost today: $0.00" }
        let cost = d.dollars > 0 && d.dollars < 0.01 ? "under $0.01" : String(format: "about $%.2f", d.dollars)
        let missing = d.unpriced > 0 ? " + \(d.unpriced) at unknown price" : ""
        return "Cost today: \(cost)\(missing) · \(d.requests) AI calls · \(d.tokens.formatted()) tokens"
    }

    private var current: Day {
        let key = MemoryStore.dayKey(now())
        return today.day == key ? today : Day(day: key)
    }
}
