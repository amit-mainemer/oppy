import Foundation

enum WakeWord {
    // Spellings recognizers produce for "Wall-E", in English and Hebrew.
    private static let pattern =
        #"(?<!\p{L})(?:wall[\s\-·•.]*(?:ee|ie|ey|e|y)|wal+[iy]e?|wol+(?:[iy]e?|ey)|"#
        + #"וו?אל[\s\-־]*אי|וואלי|וול[\s\-־]*(?:אי|י|e))(?!\p{L})"#

    private static let separators = CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters)

    static func range(in text: String) -> Range<String.Index>? {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive])
    }

    // "by" and "buy" only count next to the name, since recognizers mix them up with "bye".
    private static let farewell = #"^(?:(?:ok|okay|thanks|thank you|תודה|אוקיי)\s+)?(?:(?:good\s?)?bye(?:\s?bye)?|ביי(?:\s?ביי)?|להתראות)$"#
    private static let farewellWithName = #"^(?:(?:ok|okay|thanks|thank you|תודה|אוקיי)\s+)?(?:(?:good\s?)?(?:bye|by|buy)(?:\s?bye)?|ביי?(?:\s?ביי)?|להתראות)$"#
    private static let noise: Set<String> = ["you", "thank you", "thanks for watching", "תודה", "תודה רבה"]

    static func isGoodbye(_ text: String) -> Bool {
        guard text.count <= K.Wake.maxGoodbyeChars else { return false }
        let named = range(in: text)
        let rest = named.map { text.replacingCharacters(in: $0, with: " ") } ?? text
        return plain(rest).range(of: named == nil ? farewell : farewellWithName, options: .regularExpression) != nil
    }

    /// Phrases Whisper invents from silence, or that need no action.
    static func isNoise(_ text: String) -> Bool { plain(text).isEmpty || noise.contains(plain(text)) }

    private static func plain(_ text: String) -> String {
        text.lowercased().components(separatedBy: separators).filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func hasCommand(after range: Range<String.Index>, in text: String) -> Bool {
        text[range.upperBound...].contains { $0.isLetter || $0.isNumber }
    }

    /// Drops the wake word and anything said before it. Empty when only the wake word was said.
    static func command(in text: String, searchPrefix: Int = K.Wake.searchPrefix) -> String {
        guard let r = range(in: text),
              text.distance(from: text.startIndex, to: r.lowerBound) <= searchPrefix else { return text.trimmed }
        if hasCommand(after: r, in: text) {
            return String(text[r.upperBound...].drop { $0.unicodeScalars.allSatisfy(separators.contains) }).trimmed
        }
        let before = text[..<r.lowerBound].trimmingCharacters(in: separators)
        return before.isEmpty || ["hey", "hi", "ok", "okay", "היי", "הי"].contains(before.lowercased()) ? "" : text.trimmed
    }
}
