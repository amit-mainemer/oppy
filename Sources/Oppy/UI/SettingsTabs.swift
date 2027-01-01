import SwiftUI

struct SpeechTab: View {
    @ObservedObject var settings: AppSettings
    @StateObject private var downloader = ModelDownloader()
    @State private var refresh = 0

    var body: some View {
        Form {
            Picker("Engine", selection: $settings.sttEngine) {
                ForEach(STTEngine.allCases) { Text($0.label).tag($0) }
            }
            .onChange(of: settings.sttEngine) { _ in WhisperServer.shared.stop() }
            Picker("Language you speak", selection: $settings.sttLanguage) {
                ForEach(K.Presets.languages, id: \.code) { Text($0.label).tag($0.code) }
                if !K.Presets.languages.contains(where: { $0.code == settings.sttLanguage }) {
                    Text(settings.sttLanguage).tag(settings.sttLanguage)
                }
            }
            if settings.sttEngine == .localWhisper { local } else { endpoint }
            TestRow(label: "Test speech") { try await Transcriber.ping(); return "Works" }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder private var local: some View {
        Section("whisper.cpp") {
            LabeledContent("Server binary") {
                if let bin = WhisperLocator.binary {
                    Text(WhisperLocator.isBundled ? "Bundled" : bin.path).foregroundStyle(.secondary)
                } else {
                    Text("Not found — use the full build or `brew install whisper-cpp`").foregroundStyle(.orange)
                }
            }
            Picker("Model", selection: $settings.whisperModelPath) {
                Text("Auto").tag("")
                ForEach(WhisperLocator.models, id: \.path) { Text($0.lastPathComponent).tag($0.path) }
            }
            .id(refresh)
            .onChange(of: settings.whisperModelPath) { _ in WhisperServer.shared.stop() }
        }
        Section {
            ForEach(K.Whisper.models, id: \.file) { m in
                LabeledContent(m.label) {
                    if downloader.downloading == m.file {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Download") { downloader.download(m.file) }
                            .disabled(downloader.downloading != nil)
                    }
                }
            }
            if let err = downloader.error { Text(err).foregroundStyle(.red).font(.caption) }
        } header: {
            Text("Download a model")
        } footer: {
            Text("For Hebrew and other languages pick a multilingual model; Large v3 Turbo is the most accurate.")
        }
        .onChange(of: downloader.downloading) { _ in refresh += 1 }
    }

    @ViewBuilder private var endpoint: some View {
        Section("Speech service") {
            PresetPicker(presets: K.Presets.stt, selection: settings.sttPreset) { settings.selectSTT($0) }
            TextField("Endpoint URL", text: $settings.sttURL)
            TextField("Model", text: $settings.sttModel)
            KeyField(url: settings.sttURL, key: $settings.sttKey)
            if settings.canReuseLLMKey {
                Button("Use the same key as the model") { settings.sttKey = settings.llmKey }
            }
        }
    }
}

struct ModelTab: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            FreeModels(settings: settings)
            Section {
                PresetPicker(presets: K.Presets.llm, selection: settings.llmPreset) { settings.selectLLM($0) }
                TextField("Base URL", text: $settings.llmBaseURL)
                TextField("Model", text: $settings.llmModel)
                KeyField(url: settings.llmBaseURL, key: $settings.llmKey)
                TestRow(label: "Test connection") { try await LLMClient.current.ping() }
            } header: {
                Text("Model service")
            } footer: {
                Text("Any OpenAI-compatible service. The model must support images and tools. Keys are kept in your Keychain.")
            }
            Section("Agent") {
                Toggle("Let Oppy look at the screen when needed", isOn: $settings.sendScreenshots)
                Stepper("Max steps: \(settings.maxSteps)", value: $settings.maxSteps, in: 3...60)
            }
        }
        .formStyle(.grouped)
    }
}
