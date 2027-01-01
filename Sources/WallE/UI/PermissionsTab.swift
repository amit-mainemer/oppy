import AppKit
import SwiftUI

struct PermissionsTab: View {
    @State private var granting = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            Form {
                Section {
                    row("Microphone", "Hear your commands", Permissions.mic) {
                        Task { if !(await Permissions.requestMic()) { Permissions.open(.microphone) } }
                    }
                    row("Speech Recognition", "Notice “Wall-E”, on this Mac only", Permissions.speech) {
                        Task { if !(await Permissions.requestSpeech()) { Permissions.open(.speech) } }
                    }
                    row("Accessibility", "Type, press keys and click", Permissions.accessibility) {
                        Task {
                            await Permissions.promptAccessibility(clearOld: true)
                            Permissions.open(.accessibility)
                        }
                    }
                    row("Screen Recording", "See the screen", Permissions.screen) {
                        Permissions.requestScreen()
                        Permissions.open(.screen)
                    }
                    row("Automation", "Control apps; macOS also asks once per app", Permissions.automation) {
                        Task { if !(await Permissions.requestAutomation()) { Permissions.open(.automation) } }
                    }
                }
                if !allGranted {
                    Section {
                        LabeledContent {
                            Button("Reset and ask again") { resetAndAsk() }.disabled(granting)
                        } label: {
                            Text("Already on in System Settings?")
                            Text("It may belong to an older version of WallE. Granted ones are kept.")
                        }
                    }
                }
                Section {
                    HStack {
                        Button("Grant all…") { grantAll() }.disabled(granting || allGranted)
                        Spacer()
                        Button("Restart WallE") { Self.restart() }
                    }
                } footer: {
                    Text("macOS asks you to approve each one.")
                }
            }
            .formStyle(.grouped)
        }
        .task {
            await Permissions.wakeSystemEvents()
            while !Task.isCancelled, !(await Permissions.refreshScreen()) {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
    }

    private func resetAndAsk() {
        granting = true
        Task {
            await Permissions.resetMissing()
            grantAll()
        }
    }

    private var allGranted: Bool {
        Permissions.mic && Permissions.speech && Permissions.accessibility && Permissions.screen && Permissions.automation
    }

    private func grantAll() {
        granting = true
        Task {
            _ = await Permissions.requestMic()
            _ = await Permissions.requestSpeech()
            if !Permissions.automation { _ = await Permissions.requestAutomation() }
            if !Permissions.screen { Permissions.requestScreen() }
            if !Permissions.accessibility { await Permissions.promptAccessibility(clearOld: true) }
            granting = false
        }
    }

    private static func restart() {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        // The path is passed as an argument, so spaces and quotes are safe.
        p.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        guard (try? p.run()) != nil else { return }
        NSApp.terminate(nil)
    }

    private func row(_ title: String, _ hint: String, _ granted: Bool, _ fix: @escaping () -> Void) -> some View {
        LabeledContent {
            if granted {
                Label("Granted", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Grant", action: fix)
            }
        } label: {
            Text(title)
            Text(hint)
        }
    }
}
