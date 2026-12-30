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
            TextField("Language (blank = auto)", text: $settings.sttLanguage)
            if settings.sttEngine == .localWhisper { local } else { endpoint }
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
        Section("Download a model") {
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
        }
        .onChange(of: downloader.downloading) { _ in refresh += 1 }
    }

    @ViewBuilder private var endpoint: some View {
        Section("OpenAI-compatible /audio/transcriptions") {
            TextField("Endpoint URL", text: $settings.sttURL)
            TextField("Model", text: $settings.sttModel)
            SecureField("API key (optional)", text: $settings.sttKey)
            Text("speaches / faster-whisper: http://localhost:8000/v1/audio/transcriptions\nLiteLLM: http://localhost:4000/v1/audio/transcriptions")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct ModelTab: View {
    @ObservedObject var settings: AppSettings
    @State private var testResult: String?
    @State private var testing = false

    var body: some View {
        Form {
            Section("OpenAI-compatible /chat/completions (multimodal + tools)") {
                TextField("Base URL", text: $settings.llmBaseURL)
                TextField("Model", text: $settings.llmModel)
                SecureField("API key", text: $settings.llmKey)
                Text("LiteLLM: http://localhost:4000/v1 · Ollama: http://localhost:11434/v1 · LM Studio: http://localhost:1234/v1 · OpenAI: https://api.openai.com/v1")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Agent") {
                Toggle("Send a screenshot with each request", isOn: $settings.sendScreenshots)
                Stepper("Max steps: \(settings.maxSteps)", value: $settings.maxSteps, in: 3...40)
            }
            HStack {
                Button(testing ? "Testing…" : "Test connection") { test() }.disabled(testing)
                if let r = testResult { Text(r).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
            }
        }
        .formStyle(.grouped)
    }

    private func test() {
        testing = true
        testResult = nil
        Task {
            do { testResult = "✓ \(try await LLMClient.current.ping())" }
            catch { testResult = "✗ \(error.localizedDescription)" }
            testing = false
        }
    }
}
