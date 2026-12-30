import AppKit

final class OverlayPanel: NSPanel {
    init(content: NSView) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: K.Panel.width, height: K.Panel.height),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        isFloatingPanel = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        contentView = content
        setFrameOrigin(Self.savedOrigin() ?? Self.defaultOrigin())
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func saveOrigin() {
        UserDefaults.standard.set(NSStringFromPoint(frame.origin), forKey: K.Keys.panelOrigin)
    }

    func resetOrigin() {
        UserDefaults.standard.removeObject(forKey: K.Keys.panelOrigin)
        setFrameOrigin(Self.defaultOrigin())
    }

    private static func defaultOrigin() -> NSPoint {
        let vf = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(x: vf.minX + K.Panel.margin, y: vf.maxY - K.Panel.height - K.Panel.margin / 2)
    }

    private static func savedOrigin() -> NSPoint? {
        guard let s = UserDefaults.standard.string(forKey: K.Keys.panelOrigin) else { return nil }
        let p = NSPointFromString(s)
        let visible = NSScreen.screens.contains { $0.frame.insetBy(dx: -40, dy: -40).contains(p) }
        return visible ? p : nil
    }
}
