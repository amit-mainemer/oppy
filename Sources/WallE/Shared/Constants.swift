import Foundation

enum K {
    static let appName = "WallE"
    static let bundleID = "io.github.walle.WallE"
    static let keychainService = "WallE"

    enum Defaults {
        static let sttURL = "http://localhost:8000/v1/audio/transcriptions"
        static let sttModel = "whisper-1"
        static let llmBaseURL = "http://localhost:4000/v1"
        static let llmModel = "gpt-4o"
        static let maxSteps = 15
        static let silenceSeconds = 1.2
        static let robotScale = 1.0
    }

    enum Keys {
        static let sttEngine = "sttEngine"
        static let sttURL = "sttURL"
        static let sttModel = "sttModel"
        static let sttLanguage = "sttLanguage"
        static let sttKey = "sttKey"
        static let whisperModelPath = "whisperModelPath"
        static let llmBaseURL = "llmBaseURL"
        static let llmModel = "llmModel"
        static let llmKey = "llmKey"
        static let sendScreenshots = "sendScreenshots"
        static let confirmPolicy = "confirmPolicy"
        static let hotkey = "hotkey"
        static let maxSteps = "maxSteps"
        static let silenceSeconds = "silenceSeconds"
        static let robotScale = "robotScale"
        static let panelOrigin = "panelOrigin"
        static let didOnboard = "didOnboard"
    }

    enum Audio {
        static let sampleRate = 16_000.0
        static let noSpeechTimeout = 7.0
        static let maxDuration = 45.0
        static let minThreshold: Float = 0.012
        static let noiseMultiplier: Float = 2.5
        static let calibrationSeconds = 0.3
    }

    enum Agent {
        static let memoryTTL: TimeInterval = 600
        static let memoryTurns = 6
        static let shellTimeout = 60.0
        static let maxShellTimeout = 300.0
        static let maxToolOutput = 6000
        static let maxReplyChars = 220
        static let requestTimeout: TimeInterval = 180
    }

    enum Screen {
        static let maxWidth: CGFloat = 1280
        static let jpegQuality = 0.6
    }

    enum Panel {
        static let width: CGFloat = 480
        static let height: CGFloat = 240
        static let margin: CGFloat = 12
        static let bubbleMaxWidth: CGFloat = 330
    }

    enum Whisper {
        static let binaryName = "whisper-server"
        static let searchPaths = ["/opt/homebrew/bin", "/usr/local/bin"]
        static let startupTimeout = 30.0
        static let modelBaseURL = "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/"
        static let models: [(file: String, label: String)] = [
            ("ggml-tiny.en-q5_1.bin", "Tiny English (31 MB)"),
            ("ggml-base.en-q5_1.bin", "Base English (57 MB)"),
            ("ggml-small.en-q5_1.bin", "Small English (181 MB)"),
            ("ggml-base-q5_1.bin", "Base Multilingual (57 MB)"),
            ("ggml-small-q5_1.bin", "Small Multilingual (181 MB)"),
            ("ggml-large-v3-turbo-q5_0.bin", "Large v3 Turbo (547 MB)"),
        ]
    }

    enum HotKeyID {
        static let talk: UInt32 = 1
        static let type: UInt32 = 2
        static let escape: UInt32 = 3
    }

    enum Linger {
        static let minimum = 4.0
        static let perChar = 0.07
        static let maximum = 15.0
        static let error = 8.0
        static let short = 2.5
    }
}
