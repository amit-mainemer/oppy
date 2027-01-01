import CoreGraphics
import Foundation

enum Keyboard {
    private static let chunkSize = 16
    private static let delay: UInt64 = 12_000_000

    static func type(_ text: String) async throws {
        let src = CGEventSource(stateID: .hidSystemState)
        let lines = text.components(separatedBy: "\n")
        for (i, line) in lines.enumerated() {
            let chars = Array(line)
            for start in stride(from: 0, to: chars.count, by: chunkSize) {
                try Task.checkCancellation()
                let utf16 = Array(String(chars[start..<min(start + chunkSize, chars.count)]).utf16)
                for down in [true, false] {
                    let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down)
                    // Otherwise a shortcut pressed just before leaves Command "held" and letters are lost.
                    e?.flags = []
                    e?.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: utf16)
                    e?.post(tap: .cghidEventTap)
                }
                try? await Task.sleep(nanoseconds: delay)
            }
            if i < lines.count - 1 { tap(KeyCodes.returnKey, flags: [], src: src) }
        }
    }

    /// Accepts combos like "cmd+t" or a comma list "cmd+l, cmd+c".
    static func press(_ spec: String) async throws {
        for combo in spec.split(separator: ",") {
            try Task.checkCancellation()
            var flags: CGEventFlags = []
            var key: CGKeyCode?
            for part in combo.lowercased().split(separator: "+").map({ String($0).trimmed }) {
                if let m = KeyCodes.modifiers[part] { flags.insert(m) }
                else if let k = KeyCodes.map[part] { key = k }
                else { throw WallEError("Unknown key: \(part)") }
            }
            guard let key else { throw WallEError("No key in: \(combo)") }
            tap(key, flags: flags, src: CGEventSource(stateID: .hidSystemState))
            try? await Task.sleep(nanoseconds: delay * 4)
        }
    }

    private static func tap(_ key: CGKeyCode, flags: CGEventFlags, src: CGEventSource?) {
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: key, keyDown: down)
            e?.flags = flags
            e?.post(tap: .cghidEventTap)
        }
    }
}
