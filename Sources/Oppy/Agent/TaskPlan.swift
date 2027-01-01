import Foundation

/// The checklist for a longer request. Oppy can't finish while it has open steps.
struct TaskPlan {
    enum Status: String, CaseIterable { case pending, done, blocked }
    struct Step: Equatable {
        let text: String
        let status: Status
    }

    private(set) var steps: [Step] = []
    private var reminders = 0

    var open: [Step] { steps.filter { $0.status == .pending } }

    /// What to show while working, like "2/5 Compare prices".
    var progress: String? {
        guard let next = steps.firstIndex(where: { $0.status == .pending }) else { return nil }
        return "\(next + 1)/\(steps.count) \(steps[next].text.clipped(60))"
    }

    mutating func update(_ raw: Any?) throws {
        let parsed = (raw as? [JSON] ?? []).compactMap { item -> Step? in
            guard let text = (item["step"] as? String)?.trimmed, !text.isEmpty else { return nil }
            return Step(text: text, status: Status(rawValue: item["status"] as? String ?? "") ?? .pending)
        }
        guard !parsed.isEmpty else { throw OppyError("Missing steps.") }
        // Real progress earns new reminders.
        if parsed.filter({ $0.status != .pending }).count > steps.filter({ $0.status != .pending }).count { reminders = 0 }
        steps = parsed
    }

    /// The message that sends Oppy back to work, or nil when he may finish.
    mutating func reminder() -> String? {
        guard !open.isEmpty, reminders < K.Agent.maxReminders else { return nil }
        reminders += 1
        return """
        Not finished. These steps of your plan are still open: \(open.map(\.text).joined(separator: "; ")).
        Do the next one now with your tools. If a step is already done, or truly can't be done after trying another way, \
        update the plan to say so, then finish.
        """
    }
}
