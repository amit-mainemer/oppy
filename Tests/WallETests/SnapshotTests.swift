import SwiftUI
import XCTest
@testable import WallE

/// Writes PNGs of the windows when SNAPSHOT_DIR is set; otherwise skipped.
@MainActor
final class SnapshotTests: XCTestCase {
    func testWindows() async throws {
        guard let out = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { throw XCTSkip("SNAPSHOT_DIR not set") }
        Keychain.service = "WallE-tests"
        let s = AppSettings.shared
        s.selectLLM("OpenAI")
        s.selectSTT("OpenAI")
        for step in SetupStep.allCases {
            try await snap(SetupView(settings: s, step: step, finish: {}), K.Window.setup, "\(out)/setup-\(step.rawValue).png")
        }
        s.sttEngine = .localWhisper
        try await snap(SpeechTab(settings: s), K.Window.settings, "\(out)/speech-local.png")
        s.sttEngine = .endpoint
        let c = AppController.shared
        c.status("$ npm run build")
        try await snap(BubbleView(controller: c), CGSize(width: 340, height: 90), "\(out)/bubble-working.png")
        let overlay = OverlayView(controller: c, settings: s, actions: OverlayActions(openSettings: {}, hide: {}, quit: {}))
        let panel = CGSize(width: K.Panel.width, height: K.Panel.height)
        try await snap(overlay, panel, "\(out)/overlay-short.png")
        c.status(String(repeating: "Checking your files ", count: 6))
        try await snap(overlay, panel, "\(out)/overlay-long.png")
        c.cancel()
        let store = MemoryStore(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        try store.remember("My projects are in ~/Projects")
        store.record(user: "תפתח לי טבלת תקציב", reply: "הטבלה פתוחה ב-Numbers.", actions: [])
        try await snap(MemoryTab(settings: s, store: store), K.Window.settings, "\(out)/memory.png")
    }

    private func snap<V: View>(_ view: V, _ size: CGSize, _ path: String) async throws {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        w.contentView = host
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(nanoseconds: 300_000_000)
        let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: path))
    }
}
