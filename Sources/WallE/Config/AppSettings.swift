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
    }
}
