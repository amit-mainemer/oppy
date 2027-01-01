import Foundation

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    private let d = UserDefaults.standard

    @Published var sttEngine: STTEngine { didSet { d.set(sttEngine.rawValue, forKey: K.Keys.sttEngine) } }
    @Published var sttURL: String { didSet { d.set(sttURL, forKey: K.Keys.sttURL) } }
    @Published var sttModel: String { didSet { d.set(sttModel, forKey: K.Keys.sttModel) } }
    @Published var sttLanguage: String { didSet { d.set(sttLanguage, forKey: K.Keys.sttLanguage) } }
    @Published var sttKey: String { didSet { Keychain.set(sttKey, for: K.Keys.sttKey) } }
    @Published var whisperModelPath: String { didSet { d.set(whisperModelPath, forKey: K.Keys.whisperModelPath) } }

    @Published var llmBaseURL: String { didSet { d.set(llmBaseURL, forKey: K.Keys.llmBaseURL) } }
    @Published var llmModel: String { didSet { d.set(llmModel, forKey: K.Keys.llmModel) } }
    @Published var llmKey: String { didSet { Keychain.set(llmKey, for: K.Keys.llmKey) } }
    @Published var sendScreenshots: Bool { didSet { d.set(sendScreenshots, forKey: K.Keys.sendScreenshots) } }
    @Published var maxSteps: Int { didSet { d.set(maxSteps, forKey: K.Keys.maxSteps) } }

    @Published var confirmPolicy: ConfirmPolicy { didSet { d.set(confirmPolicy.rawValue, forKey: K.Keys.confirmPolicy) } }
    @Published var hotkey: HotkeyPreset { didSet { d.set(hotkey.rawValue, forKey: K.Keys.hotkey) } }
    @Published var silenceSeconds: Double { didSet { d.set(silenceSeconds, forKey: K.Keys.silenceSeconds) } }
    @Published var robotScale: Double { didSet { d.set(robotScale, forKey: K.Keys.robotScale) } }
    @Published var wakeEnabled: Bool { didSet { d.set(wakeEnabled, forKey: K.Keys.wakeEnabled) } }
    @Published var memoryEnabled: Bool { didSet { d.set(memoryEnabled, forKey: K.Keys.memoryEnabled) } }
    @Published var soundsEnabled: Bool { didSet { d.set(soundsEnabled, forKey: K.Keys.soundsEnabled) } }
    @Published var keepListening: Bool { didSet { d.set(keepListening, forKey: K.Keys.keepListening) } }
    @Published var editor: EditorApp { didSet { d.set(editor.rawValue, forKey: K.Keys.editor) } }

    private init() {
        d.register(defaults: [
            K.Keys.sttURL: K.Defaults.sttURL,
            K.Keys.sttModel: K.Defaults.sttModel,
            K.Keys.llmBaseURL: K.Defaults.llmBaseURL,
            K.Keys.llmModel: K.Defaults.llmModel,
            K.Keys.sendScreenshots: true,
            K.Keys.maxSteps: K.Defaults.maxSteps,
            K.Keys.silenceSeconds: K.Defaults.silenceSeconds,
            K.Keys.robotScale: K.Defaults.robotScale,
            K.Keys.wakeEnabled: true,
            K.Keys.memoryEnabled: true,
            K.Keys.soundsEnabled: true,
            K.Keys.keepListening: true,
        ])
        let defaultEngine: STTEngine = WhisperLocator.binary != nil ? .localWhisper : .endpoint
        sttEngine = STTEngine(rawValue: d.string(forKey: K.Keys.sttEngine) ?? "") ?? defaultEngine
        sttURL = d.string(forKey: K.Keys.sttURL) ?? K.Defaults.sttURL
        sttModel = d.string(forKey: K.Keys.sttModel) ?? K.Defaults.sttModel
        sttLanguage = d.string(forKey: K.Keys.sttLanguage) ?? ""
        sttKey = Keychain.get(K.Keys.sttKey)
        whisperModelPath = d.string(forKey: K.Keys.whisperModelPath) ?? ""
        llmBaseURL = d.string(forKey: K.Keys.llmBaseURL) ?? K.Defaults.llmBaseURL
        llmModel = d.string(forKey: K.Keys.llmModel) ?? K.Defaults.llmModel
        llmKey = Keychain.get(K.Keys.llmKey)
        sendScreenshots = d.bool(forKey: K.Keys.sendScreenshots)
        maxSteps = d.integer(forKey: K.Keys.maxSteps)
        confirmPolicy = ConfirmPolicy(rawValue: d.string(forKey: K.Keys.confirmPolicy) ?? "") ?? .risky
        hotkey = HotkeyPreset(rawValue: d.string(forKey: K.Keys.hotkey) ?? "") ?? .optSpace
        silenceSeconds = d.double(forKey: K.Keys.silenceSeconds)
        robotScale = d.double(forKey: K.Keys.robotScale)
        wakeEnabled = d.bool(forKey: K.Keys.wakeEnabled)
        memoryEnabled = d.bool(forKey: K.Keys.memoryEnabled)
        soundsEnabled = d.bool(forKey: K.Keys.soundsEnabled)
        keepListening = d.bool(forKey: K.Keys.keepListening)
        editor = EditorApp(rawValue: d.string(forKey: K.Keys.editor) ?? "") ?? .auto
    }

    // MARK: - Service presets

    var llmPreset: String { Self.preset(K.Presets.llm, llmBaseURL) }
    var sttPreset: String { Self.preset(K.Presets.stt, sttURL) }

    /// Each service keeps its own key, so one provider's key is never sent to another.
    func selectLLM(_ name: String) {
        guard name != llmPreset else { return }
        Keychain.set(llmKey, for: "\(K.Keys.llmKey)@\(llmPreset)")
        let p = K.Presets.llm.first { $0.name == name }
        llmBaseURL = p?.url ?? ""
        llmModel = p?.model ?? ""
        llmKey = Keychain.get("\(K.Keys.llmKey)@\(name)")
    }

    func useFree(_ option: FreeModel) {
        selectLLM(option.service)
        llmModel = option.model
    }

    func isUsing(_ option: FreeModel) -> Bool { llmPreset == option.service && llmModel == option.model }

    func selectSTT(_ name: String) {
        guard name != sttPreset else { return }
        Keychain.set(sttKey, for: "\(K.Keys.sttKey)@\(sttPreset)")
        let p = K.Presets.stt.first { $0.name == name }
        sttURL = p?.url ?? ""
        sttModel = p?.model ?? ""
        sttKey = Keychain.get("\(K.Keys.sttKey)@\(name)")
    }

    /// True when speech and LLM use the same provider, so the key can be reused.
    var canReuseLLMKey: Bool {
        guard !llmKey.isEmpty, sttKey != llmKey, let a = URL(string: llmBaseURL), let b = URL(string: sttURL) else { return false }
        return a.host != nil && a.host == b.host && a.port == b.port && a.scheme == b.scheme
    }

    private static func preset(_ list: [ServicePreset], _ url: String) -> String {
        list.first { $0.url == url.trimmed.noTrailingSlash }?.name ?? K.Presets.custom
    }
}
