import AppKit
import AVFoundation
import ApplicationServices

enum Permissions {
    enum Pane: String {
        case microphone = "Privacy_Microphone"
        case accessibility = "Privacy_Accessibility"
        case screen = "Privacy_ScreenCapture"
        case automation = "Privacy_Automation"
    }

    static var mic: Bool { AVCaptureDevice.authorizationStatus(for: .audio) == .authorized }
    static var accessibility: Bool { AXIsProcessTrusted() }
    static var screen: Bool { CGPreflightScreenCaptureAccess() }

    static func requestMic() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .audio)
        default: return false
        }
    }

    static func promptAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func requestScreen() { _ = CGRequestScreenCaptureAccess() }

    static func open(_ pane: Pane) {
        let url = "x-apple.systempreferences:com.apple.preference.security?\(pane.rawValue)"
        if let u = URL(string: url) { NSWorkspace.shared.open(u) }
    }
}
