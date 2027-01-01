import AppKit
import ApplicationServices

/// Puts text into another app's text box: open the app, focus the box, paste.
enum TextInput {
    private static let roles: Set<String> = ["AXTextArea", "AXTextField", "AXComboBox"]

    static func write(_ text: String, app name: String, submit: Bool) async throws -> String {
        let opened = try await Apps.open(name)
        guard let app = await waitUntilFront(opened) else { throw WallEError("\(opened) didn't come to the front.") }
        guard let box = await focusBox(in: app) else {
            throw WallEError("No text box found in \(opened). Take a screenshot, click the text box, then use type_text.")
        }
        try Task.checkCancellation()
        try await paste(text)
        if submit { try await Keyboard.press("return") }
        // Web-based apps don't always expose their text, so only report what was seen.
        let seen = submit || (string(box, kAXValueAttribute) ?? "").contains(String(text.prefix(20)))
        return "Wrote the text in \(opened)\(submit ? " and pressed Return to send it" : ". It was not sent")." + (seen ? "" : " Check with a screenshot.")
    }

    /// Text in the field that has the keyboard, in any app.
    static func focusedText() -> String? {
        element(AXUIElementCreateSystemWide(), kAXFocusedUIElementAttribute).flatMap { string($0, kAXValueAttribute) }
    }

    /// The app that owns the field with the keyboard. Spotlight never counts as the app in front.
    static func focusedBundleID() -> String? {
        guard let e = element(AXUIElementCreateSystemWide(), kAXFocusedUIElementAttribute) else { return nil }
        var pid: pid_t = 0
        guard AXUIElementGetPid(e, &pid) == .success else { return nil }
        return NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
    }

    /// Finds the best text box and focuses it.
    static func focusBox(in app: NSRunningApplication) async -> AXUIElement? {
        let root = AXUIElementCreateApplication(app.processIdentifier)
        // Electron apps only describe their content after this is set.
        AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        for _ in 0..<K.Typing.findAttempts {
            if let focused = element(root, kAXFocusedUIElementAttribute), isBox(focused) { return focused }
            if let window = element(root, kAXFocusedWindowAttribute), let box = largestBox(in: window) {
                AXUIElementSetAttributeValue(box, kAXFocusedAttribute as CFString, kCFBooleanTrue)
                try? await Task.sleep(nanoseconds: K.Typing.settle)
                if let focused = element(root, kAXFocusedUIElementAttribute), isBox(focused) { return focused }
                let f = frame(box)
                await Mouse.click(CGPoint(x: f.midX, y: f.midY), double: false, right: false)
                return box
            }
            try? await Task.sleep(nanoseconds: K.Typing.settle)
        }
        return nil
    }

    /// Pastes, so line breaks don't press Return, then puts the old clipboard back.
    private static func paste(_ text: String) async throws {
        let pb = NSPasteboard.general
        let saved = (pb.pasteboardItems ?? []).map { item -> NSPasteboardItem in
            let copy = NSPasteboardItem()
            for type in item.types { if let d = item.data(forType: type) { copy.setData(d, forType: type) } }
            return copy
        }
        pb.clearContents()
        pb.setString(text, forType: .string)
        let ours = pb.changeCount
        defer {
            if pb.changeCount == ours {
                pb.clearContents()
                pb.writeObjects(saved)
            }
        }
        try await Keyboard.press("cmd+v")
        try await Task.sleep(nanoseconds: K.Typing.pasteDelay)
    }

    private static func waitUntilFront(_ name: String) async -> NSRunningApplication? {
        for _ in 0..<K.Typing.findAttempts {
            if let app = NSWorkspace.shared.frontmostApplication,
               [app.localizedName, app.bundleURL?.deletingPathExtension().lastPathComponent]
                .contains(where: { $0?.caseInsensitiveCompare(name) == .orderedSame }) { return app }
            try? await Task.sleep(nanoseconds: K.Typing.settle)
        }
        return nil
    }

    private static func largestBox(in window: AXUIElement) -> AXUIElement? {
        var queue = [window], next = 0, best: AXUIElement?, bestArea: CGFloat = 0
        while next < queue.count, next < K.Typing.maxElements {
            let e = queue[next]
            next += 1
            if isBox(e) {
                let f = frame(e), area = f.width * f.height
                if area > bestArea { (best, bestArea) = (e, area) }
            }
            queue += value(e, kAXChildrenAttribute) as? [AXUIElement] ?? []
        }
        return best
    }

    private static func isBox(_ e: AXUIElement) -> Bool {
        roles.contains(string(e, kAXRoleAttribute) ?? "") && string(e, kAXSubroleAttribute) != kAXSecureTextFieldSubrole
    }

    private static func value(_ e: AXUIElement, _ key: String) -> CFTypeRef? {
        var out: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, key as CFString, &out) == .success ? out : nil
    }

    private static func string(_ e: AXUIElement, _ key: String) -> String? { value(e, key) as? String }

    private static func element(_ e: AXUIElement, _ key: String) -> AXUIElement? {
        guard let v = value(e, key), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        return (v as! AXUIElement)
    }

    private static func frame(_ e: AXUIElement) -> CGRect {
        var r = CGRect.zero
        if let v = value(e, "AXFrame"), CFGetTypeID(v) == AXValueGetTypeID() { AXValueGetValue(v as! AXValue, .cgRect, &r) }
        return r
    }
}
