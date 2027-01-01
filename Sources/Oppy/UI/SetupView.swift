import SwiftUI

enum SetupStep: Int, CaseIterable {
    case welcome, model, speech, permissions, preferences, ready

    var title: String {
        switch self {
        case .welcome: return "Meet Oppy"
        case .model: return "Choose a model"
        case .speech: return "Choose how Oppy hears you"
        case .permissions: return "Give Oppy access"
        case .preferences: return "Make it yours"
        case .ready: return "Ready"
        }
    }

    var hint: String {
        switch self {
        case .welcome: return "Say what you want done, and it happens on your Mac."
        case .model: return "This is the brain that decides what to do."
        case .speech: return "Turn speech into text on this Mac, or with an online service."
        case .permissions: return "You can change these any time in System Settings."
        case .preferences: return "Everything here is also in Settings."
        case .ready: return "Here is where things stand."
        }
    }
}

struct SetupView: View {
    @ObservedObject var settings: AppSettings
    @State var step = SetupStep.welcome
    let finish: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            footer
        }
        .frame(width: K.Window.setup.width, height: K.Window.setup.height)
        // Lets setup resume here after the restart that Screen Recording needs.
        .onChange(of: step) { UserDefaults.standard.set($0.rawValue, forKey: K.Keys.setupStep) }
    }

    private var header: some View {
        HStack(spacing: 14) {
            RobotIcon(size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(step.title).font(.title2.weight(.semibold))
                Text(step.hint).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(20)
    }

    @ViewBuilder private var content: some View {
        switch step {
        case .welcome: welcome
        case .model: ModelTab(settings: settings)
        case .speech: SpeechTab(settings: settings)
        case .permissions: PermissionsTab()
        case .preferences: GeneralTab(settings: settings)
        case .ready: ready
        }
    }

    private var footer: some View {
        HStack {
            if step != .welcome { Button("Back") { move(-1) } }
            Spacer()
            Text("\(step.rawValue + 1) of \(SetupStep.allCases.count)").font(.caption).foregroundStyle(.secondary)
            Spacer()
            Button(step == .ready ? "Start using Oppy" : "Continue") {
                step == .ready ? finish() : move(1)
            }
            .keyboardShortcut(.defaultAction)
        }
        .padding(16)
    }

    private var welcome: some View {
        Form {
            Section("Try saying") {
                Text("“Hey Oppy, open my project in VS Code”")
                Text("“Hey Oppy, make a budget table for this month”")
                Text("“Hey Oppy, what does this page say?”")
            }
            Section("What you need") {
                Label("An API key, or a model running on this Mac", systemImage: "key")
                Label("A few macOS permissions", systemImage: "lock.shield")
            }
        }
        .formStyle(.grouped)
    }

    private var ready: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            Form {
                check("Model", !settings.llmBaseURL.isEmpty && !settings.llmModel.isEmpty && hasKey(settings.llmBaseURL, settings.llmKey),
                      settings.llmModel, "Add a key", .model)
                check("Speech", speechReady, settings.sttEngine.label, "Finish speech setup", .speech)
                check("Microphone", Permissions.mic, "Granted", "Needed to talk", .permissions)
                if settings.wakeEnabled {
                    check("“Hey Oppy” wake word", Permissions.mic && Permissions.speech, "On", "Needs Speech Recognition", .permissions)
                }
                check("Typing and clicking", Permissions.accessibility, "Granted", "Needs Accessibility", .permissions)
                check("Seeing the screen", Permissions.screen, "Granted", "Needs Screen Recording", .permissions)
            }
            .formStyle(.grouped)
        }
    }

    private var speechReady: Bool {
        switch settings.sttEngine {
        case .localWhisper:
            return WhisperLocator.binary != nil && WhisperLocator.model(preferred: settings.whisperModelPath) != nil
        case .endpoint:
            return !settings.sttURL.isEmpty && hasKey(settings.sttURL, settings.sttKey)
        }
    }

    /// Local servers usually run without a key.
    private func hasKey(_ url: String, _ key: String) -> Bool {
        !key.isEmpty || url.isLocalURL
    }

    private func check(_ title: String, _ ok: Bool, _ good: String, _ bad: String, _ fix: SetupStep) -> some View {
        LabeledContent {
            if ok {
                Label(good, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Fix") { step = fix }
            }
        } label: {
            Text(title)
            if !ok { Text(bad) }
        }
    }

    private func move(_ by: Int) { step = SetupStep(rawValue: step.rawValue + by) ?? step }
}
