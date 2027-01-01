import Foundation

enum WakeWord {
    // Spellings recognizers produce for "Oppy", in English and Hebrew.
    private static let name = #"(?:op+(?:y|ie|i|ey|ee)|op[\s\-]e|אופ+י)"#
    // Likely mishearings. They only count after a greeting or a goodbye.
    private static let misheard = #"(?:hoppy|happy(?!\s+(?:new|birthday|holidays?|hour|to)\b))"#
    private static let greeting = #"(?:hey|hi|hello|ok|okay|היי|הי)"#
    private static let end = #"(?!\p{L})"#

    // Without a greeting the name must open the sentence: "אופי" is also the Hebrew word for character.
    private static let pattern = #"(?<!\p{L})"# + greeting + #"[\s,.!\-]+(?:"# + name + "|" + misheard + ")" + end
        + #"|(?:^|(?<=[.!?\n]))[^\p{L}\p{N}]*"# + name + end
    private static let anyName = #"(?<!\p{L})(?:"# + name + "|" + misheard + ")" + end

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
        let named = text.range(of: anyName, options: [.regularExpression, .caseInsensitive])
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
        return text[..<r.lowerBound].trimmingCharacters(in: separators).isEmpty ? "" : text.trimmed
    }
}
