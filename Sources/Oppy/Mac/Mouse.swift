import CoreGraphics
import Foundation

enum Mouse {
    static func click(_ p: CGPoint, double: Bool = false, right: Bool = false) async {
        let src = CGEventSource(stateID: .hidSystemState)
        let button: CGMouseButton = right ? .right : .left
        let downType: CGEventType = right ? .rightMouseDown : .leftMouseDown
        let upType: CGEventType = right ? .rightMouseUp : .leftMouseUp
        CGEvent(mouseEventSource: src, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: button)?
            .post(tap: .cghidEventTap)
        try? await Task.sleep(nanoseconds: 40_000_000)
        for clickState in 1...(double ? 2 : 1) {
            for type in [downType, upType] {
                let e = CGEvent(mouseEventSource: src, mouseType: type, mouseCursorPosition: p, mouseButton: button)
                e?.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
                e?.post(tap: .cghidEventTap)
            }
            try? await Task.sleep(nanoseconds: 30_000_000)
        }
    }

    static func scroll(lines: Int32) {
        CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines, wheel2: 0, wheel3: 0)?
            .post(tap: .cghidEventTap)
    }
}
