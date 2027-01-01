import AppKit
import SwiftUI

MainActor.assumeIsolated {
    let args = CommandLine.arguments
    if let i = args.firstIndex(of: "--export-icon"), i + 1 < args.count {
        let renderer = ImageRenderer(content: RobotIcon(size: 1024))
        renderer.scale = 1
        guard let cg = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]),
              (try? png.write(to: URL(fileURLWithPath: args[i + 1]))) != nil else { exit(1) }
        exit(0)
    }

    if args.contains(K.checkScreenFlag) { exit(CGPreflightScreenCaptureAccess() ? 0 : 1) }

    // Before anything reads settings or memory.
    if Bundle.main.bundleIdentifier == K.bundleID { OldData.move() }

    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
