import Foundation

struct MemoryTurn: Codable, Equatable {
    let user: String
    let reply: String
    let actions: [String]
    let at: Date
}

struct DayMemory: Codable {
    let day: String
    var summary = ""
    var turns: [MemoryTurn] = []
    var isEmpty: Bool { summary.isEmpty && turns.isEmpty }
}

struct Fact: Codable, Identifiable, Equatable {
    let id: String
    var text: String
    var updated: Date
}
