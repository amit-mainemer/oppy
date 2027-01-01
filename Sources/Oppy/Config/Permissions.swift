import AppKit
import AVFoundation
import ApplicationServices
import Speech

enum Permissions {
    enum Pane: String {
        case microphone = "Privacy_Microphone"
        case speech = "Privacy_SpeechRecognition"
        case accessibility = "Privacy_Accessibility"
        case screen = "Privacy_ScreenCapture"
        case automation = "Privacy_Automation"
    }

    static var mic: Bool { AVCaptureDevice.authorizationStatus(for: .audio) == .authorized }
    static var speech: Bool { SFSpeechRecognizer.authorizationStatus() == .authorized }
    static var accessibility: Bool { AXIsProcessTrusted() }
    static var screen: Bool { screenGranted || CGPreflightScreenCaptureAccess() }
    private(set) static var screenGranted = false
    @MainActor private static var askedForScreen = false

    /// macOS caches the Screen Recording answer per process, so a fresh copy of Oppy asks for the current one.
    @discardableResult
    static func refreshScreen() async -> Bool {
        if !screen, let exe = Bundle.main.executablePath, Bundle.main.bundleIdentifier == K.bundleID {
            screenGranted = await Shell.run(exe, [K.checkScreenFlag], timeout: 5).code == 0
        }
        return screen
    }

    /// Why the wake word can't run, or nil when it can.
    static var wakeBlocker: String? {
        if !mic { return "I can't hear “Hey Oppy”: allow Microphone in Settings → Permissions." }
        if !speech { return "I can't hear “Hey Oppy”: allow Speech Recognition in Settings → Permissions." }
        return nil
    }

    static func requestMic() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .audio)
        default: return false
        }
    }

    static func requestSpeech() async -> Bool {
        guard SFSpeechRecognizer.authorizationStatus() == .notDetermined else { return speech }
        return await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
        }
    }

    private static let systemEvents = "com.apple.systemevents"

    static var automation: Bool { automationStatus(ask: false) }

    /// macOS can only report Automation status while System Events is running.
    static func wakeSystemEvents() async {
        _ = await Shell.run("/usr/bin/open", ["-g", "-b", systemEvents])
    }

    /// Grants belong to one code signature, so after an update they can look "on" yet not apply.
    /// Clears this app's missing grants so macOS asks again.
    static func resetMissing() async {
        // Both can read as "off" while granted; refresh first so a working grant is never cleared.
        await refreshScreen()
        await wakeSystemEvents()
        let services = [("Microphone", mic), ("SpeechRecognition", speech), ("Accessibility", accessibility),
                        ("ScreenCapture", screen), ("AppleEvents", automation)]
        for (name, granted) in services where !granted { await reset(name) }
    }

    private static func reset(_ service: String) async {
        _ = await Shell.run("/usr/bin/tccutil", ["reset", service, Bundle.main.bundleIdentifier ?? K.bundleID])
    }

    /// Blocks while the system prompt is open, so it runs off the main thread.
    static func requestAutomation() async -> Bool {
        await wakeSystemEvents()
        return await Task.detached { automationStatus(ask: true) }.value
    }

    private static func automationStatus(ask: Bool) -> Bool {
        let target = NSAppleEventDescriptor(bundleIdentifier: systemEvents)
        guard let desc = target.aeDesc else { return false }
        return AEDeterminePermissionToAutomateTarget(desc, typeWildCard, typeWildCard, ask) == noErr
    }

    @MainActor private static var clearedAccessibility = false

    /// An older build's entry shows as "on" but doesn't apply, so Grant clears it once before asking.
    /// Never clear on our own: that could delete an entry the user is switching on right now.
    @MainActor static func promptAccessibility(clearOld: Bool) async {
        guard !accessibility, Bundle.main.bundleIdentifier == K.bundleID else { return }
        if clearOld, !clearedAccessibility {
            clearedAccessibility = true
            await reset("Accessibility")
        }
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func requestScreen() { _ = CGRequestScreenCaptureAccess() }

    /// Asks at most once per launch, so a declined prompt doesn't nag.
    @MainActor static func requestScreenOnce() {
        guard !askedForScreen else { return }
        askedForScreen = true
        requestScreen()
    }

    static func open(_ pane: Pane) {
        let url = "x-apple.systempreferences:com.apple.preference.security?\(pane.rawValue)"
        if let u = URL(string: url) { NSWorkspace.shared.open(u) }
    }
}
