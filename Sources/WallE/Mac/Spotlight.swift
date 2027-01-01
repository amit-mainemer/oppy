import CoreGraphics
import Foundation

/// Mac-wide search through the Spotlight index, much faster than walking folders.
enum Spotlight {
    static func find(_ query: String, contents: Bool) async -> String {
        let r = await Shell.run("/usr/bin/mdfind", contents ? ["-interpret", query] : ["-name", query],
                                timeout: K.Files.searchTimeout)
        let found = paths(r.output)
        guard !found.isEmpty else { return "No matches." }
        let shown = found.prefix(K.Files.maxSpotlightResults).joined(separator: "\n")
        return found.count > K.Files.maxSpotlightResults ? shown + "\n(\(found.count) matches, narrow the query)" : shown
    }

    /// Opens the Spotlight window, types the query and reports what is really in the search field.
    static func show(_ query: String, openResult: Bool) async throws -> String {
        // The shortcut is a toggle, so don't press it when Spotlight is already open.
        if !isOpen { try await Keyboard.press("cmd+space") }
        for _ in 0..<K.Typing.findAttempts where !isOpen { try await Task.sleep(nanoseconds: K.Typing.settle) }
        guard isOpen else { throw WallEError("Spotlight didn't open. Its shortcut may not be cmd+space.") }
        try await Task.sleep(nanoseconds: K.Files.spotlightDelay)
        guard !query.isEmpty else { return "Spotlight is open and empty. Nothing was typed." }
        for _ in 0..<K.Typing.findAttempts where TextInput.focusedBundleID() != bundleID {
            try await Task.sleep(nanoseconds: K.Typing.settle / 2)
        }
        // Never type into whichever app happens to be behind Spotlight.
        guard TextInput.focusedBundleID() == bundleID else {
            throw WallEError("Spotlight is open but doesn't have the keyboard, so nothing was typed.")
        }
        // Replace whatever an earlier search left behind.
        try await Keyboard.press("cmd+a")
        try await Keyboard.type(query)
        try await Task.sleep(nanoseconds: K.Files.spotlightDelay)
        // Spotlight may complete the text, so only the start has to match.
        if let seen = TextInput.focusedText(), !seen.lowercased().hasPrefix(query.lowercased()) {
            throw WallEError("Spotlight is open, but its field says \"\(seen.clipped(80))\" instead of \"\(query)\". Try again.")
        }
        guard openResult else { return "Spotlight is open with \"\(query)\" typed in. Nothing was opened from the results." }
        try await Task.sleep(nanoseconds: K.Files.spotlightDelay * 2)
        try await Keyboard.press("return")
        return "Typed \"\(query)\" in Spotlight and opened the top result."
    }

    private static let bundleID = "com.apple.Spotlight"

    private static var isOpen: Bool {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [JSON] ?? []
        return windows.contains { w in
            let size = w[kCGWindowBounds as String] as? JSON
            // Its menu-bar icon is a window too, but a tiny one.
            return w[kCGWindowOwnerName as String] as? String == "Spotlight" && (size?["Width"] as? Double ?? 0) > 200
        }
    }

    /// Finds an installed app by its display name, which may be localized.
    static func app(_ name: String) async -> String? {
        let safe = name.replacingOccurrences(of: #"["'*\\]"#, with: "", options: .regularExpression).trimmed
        guard !safe.isEmpty else { return nil }
        let query = "kMDItemContentType == 'com.apple.application-bundle' && kMDItemDisplayName == \"*\(safe)*\"cd"
        let r = await Shell.run("/usr/bin/mdfind", [query], timeout: K.Files.searchTimeout)
        // Prefer real apps over helpers buried inside other bundles.
        return paths(r.output).filter { $0.contains("/Applications/") }.min { $0.count < $1.count }
    }

    static func paths(_ output: String) -> [String] {
        output.components(separatedBy: "\n").filter { line in
            guard line.hasPrefix("/") else { return false }
            let parts = line.components(separatedBy: "/")
            return !K.Files.skippedDirs.contains { $0 != "Library" && parts.contains($0) }
                && !Risk.isSensitive(URL(fileURLWithPath: line))
        }
    }
}
