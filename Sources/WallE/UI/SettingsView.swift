import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        TabView {
            GeneralTab(settings: settings).tabItem { Label("General", systemImage: "gearshape") }
            SpeechTab(settings: settings).tabItem { Label("Speech", systemImage: "waveform") }
            ModelTab(settings: settings).tabItem { Label("Model", systemImage: "cpu") }
            PermissionsTab().tabItem { Label("Permissions", systemImage: "lock.shield") }
        }
        .padding(16)
        .frame(width: 560, height: 470)
    }
}

struct GeneralTab: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Picker("Talk hotkey", selection: $settings.hotkey) {
                ForEach(HotkeyPreset.allCases) { Text($0.label).tag($0) }
            }
            LabeledContent("Type hotkey", value: settings.hotkey.typeLabel)
            Picker("Confirm actions", selection: $settings.confirmPolicy) {
                ForEach(ConfirmPolicy.allCases) { Text($0.label).tag($0) }
            }
            LabeledContent("Stop after silence") {
                Slider(value: $settings.silenceSeconds, in: 0.6...3, step: 0.1)
                Text(String(format: "%.1fs", settings.silenceSeconds)).monospacedDigit().frame(width: 40)
            }
            LabeledContent("Robot size") {
                Slider(value: $settings.robotScale, in: 0.6...1.6, step: 0.1)
                Text(String(format: "%.1f×", settings.robotScale)).monospacedDigit().frame(width: 40)
            }
            Text("Click the robot or press the hotkey to talk. Esc cancels. Drag to move.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }
}

struct PermissionsTab: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            Form {
                row("Microphone", "Hear your commands", Permissions.mic) {
                    Task { if !(await Permissions.requestMic()) { Permissions.open(.microphone) } }
                }
                row("Accessibility", "Type, press keys and click", Permissions.accessibility) {
                    Permissions.promptAccessibility()
                    Permissions.open(.accessibility)
                }
                row("Screen Recording", "See the screen (multimodal)", Permissions.screen) {
                    Permissions.requestScreen()
                    Permissions.open(.screen)
                }
                LabeledContent {
                    Button("Open") { Permissions.open(.automation) }
                } label: {
                    VStack(alignment: .leading) {
                        Text("Automation")
                        Text("Control apps via AppleScript; macOS asks per app")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
        }
    }

    private func row(_ title: String, _ hint: String, _ granted: Bool, _ fix: @escaping () -> Void) -> some View {
        LabeledContent {
            if granted {
                Label("Granted", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Grant", action: fix)
            }
        } label: {
            VStack(alignment: .leading) {
                Text(title)
                Text(hint).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
