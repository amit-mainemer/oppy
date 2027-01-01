import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    var runSetup: () -> Void

    var body: some View {
        TabView {
            GeneralTab(settings: settings, runSetup: runSetup).tabItem { Label("General", systemImage: "gearshape") }
            ModelTab(settings: settings).tabItem { Label("Model", systemImage: "cpu") }
            SpeechTab(settings: settings).tabItem { Label("Speech", systemImage: "waveform") }
            MemoryTab(settings: settings).tabItem { Label("Memory", systemImage: "brain") }
            PermissionsTab().tabItem { Label("Permissions", systemImage: "lock.shield") }
        }
        .padding(16)
        .frame(width: K.Window.settings.width, height: K.Window.settings.height)
    }
}

struct GeneralTab: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject private var controller = AppController.shared
    var runSetup: (() -> Void)?
    @State private var loginItem = LoginItem.isEnabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Section("Talking") {
                Toggle(isOn: $settings.wakeEnabled) {
                    Text("Listen for “Hey Oppy”")
                    Text("Detected on this Mac. Only what you say next goes to your speech engine.")
                }
                Toggle(isOn: $settings.keepListening) {
                    Text("Keep listening after replies")
                    Text("Until you say “Bye Oppy” or press Stop.")
                }
                if let p = controller.wakeProblem { Text(p).font(.caption).foregroundStyle(.orange) }
                Picker("Talk hotkey", selection: $settings.hotkey) {
                    ForEach(HotkeyPreset.allCases) { Text($0.label).tag($0) }
                }
                LabeledContent("Type hotkey", value: settings.hotkey.typeLabel)
                LabeledContent("Stop after silence") {
                    Slider(value: $settings.silenceSeconds, in: 0.6...3, step: 0.1)
                    Text(String(format: "%.1fs", settings.silenceSeconds)).monospacedDigit().frame(width: 40)
                }
            }
            Section("Working") {
                Picker("Confirm actions", selection: $settings.confirmPolicy) {
                    ForEach(ConfirmPolicy.allCases) { Text($0.label).tag($0) }
                }
                Picker("Code editor", selection: $settings.editor) {
                    ForEach(EditorApp.allCases) { Text($0.label).tag($0) }
                }
            }
            Section("App") {
                Toggle("Open at login", isOn: $loginItem)
                    .onChange(of: loginItem) { setLogin($0) }
                if let e = loginError { Text(e).font(.caption).foregroundStyle(.red) }
                Toggle("Robot sounds", isOn: $settings.soundsEnabled)
                LabeledContent("Robot size") {
                    Slider(value: $settings.robotScale, in: 0.6...1.6, step: 0.1)
                    Text(String(format: "%.1f×", settings.robotScale)).monospacedDigit().frame(width: 40)
                }
                if let runSetup { Button("Run setup again…", action: runSetup) }
            }
        }
        .formStyle(.grouped)
    }

    private func setLogin(_ on: Bool) {
        guard on != LoginItem.isEnabled else { return }
        do {
            try LoginItem.set(on)
            loginError = nil
        } catch {
            loginError = error.localizedDescription
            loginItem = LoginItem.isEnabled
        }
    }
}
