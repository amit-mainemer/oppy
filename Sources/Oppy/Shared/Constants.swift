import Foundation

enum K {
    static let appName = "Oppy"
    static let bundleID = "io.github.amit-mainemer.oppy"
    /// The app's first name and id. Local builds still use them, so permissions and saved keys keep working.
    static let oldName = "WallE"
    static let oldBundleID = "io.github.walle.WallE"
    /// False in tests and other tools that only load this code.
    static let isApp = [bundleID, oldBundleID].contains(Bundle.main.bundleIdentifier)
    static let keychainService = Bundle.main.bundleIdentifier == oldBundleID ? oldName : appName

    enum Defaults {
        static let sttURL = "http://localhost:8000/v1/audio/transcriptions"
        static let sttModel = "whisper-1"
        static let llmBaseURL = "http://localhost:4000/v1"
        static let llmModel = "gpt-5.6-sol"
        static let maxSteps = 30
        static let silenceSeconds = 1.2
        static let robotScale = 0.8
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
        static let didSetup = "didSetup"
        static let setupStep = "setupStep"
        static let wakeEnabled = "wakeEnabled"
        static let memoryEnabled = "memoryEnabled"
        static let editor = "editor"
        static let soundsEnabled = "soundsEnabled"
        static let keepListening = "keepListening"
    }

    enum Audio {
        static let sampleRate = 16_000.0
        static let noSpeechTimeout = 7.0
        static let maxDuration = 45.0
        static let minThreshold: Float = 0.012
        static let noiseMultiplier: Float = 2.5
        static let calibrationSeconds = 0.3
        static let wakeNoSpeechTimeout = 5.0
        static let openMicPreroll = 1.0
        static let openMicVoicedBuffers = 3
    }

    enum Sound {
        static let sampleRate = 44_100.0
        static let volume: Float = 0.25
        static let workVolume: Float = 0.12
        static let workInterval = 9.0
        static let echoTail = 0.15
    }

    enum Wake {
        static let locale = "en-US"
        static let phrases = ["Hey Oppy", "Oppy", "Hi Oppy"]
        static let prerollSeconds = 2.5
        static let minThreshold: Float = 0.006
        static let noiseMultiplier: Float = 2
        static let maxFloor: Float = 0.05
        static let silenceSeconds = 1.2
        static let maxSession = 50.0
        static let maxErrors = 5
        static let retryInterval = 5.0
        static let searchPrefix = 30
        static let followUpPrefix = 6
        static let maxGoodbyeChars = 40
    }

    enum Memory {
        static let dayStartHour = 4
        static let keepDays = 7
        static let maxTurns = 24
        static let keepTurnsAfterCompact = 10
        static let chatMinutes = 30.0
        static let maxTranscriptChars = 600
        static let maxChatExchanges = 8
        static let maxChatToolChars = 1500
        static let maxFoundPaths = 3
        static let hardMaxTurns = 40
        static let maxFacts = 60
        static let mergeFactsAt = 40
        static let maxFactChars = 300
        static let maxTurnChars = 400
        static let maxSummaryChars = 1500
        static let maxPreviousDayChars = 800
        static let maxActions = 8
    }

    enum Files {
        static let maxReadLines = 400
        static let maxReadBytes = 2_000_000
        static let searchTimeout = 30.0
        static let maxSpotlightResults = 30
        static let spotlightDelay: UInt64 = 400_000_000
        static let skippedDirs = ["node_modules", ".git", ".build", "dist", "build", "Pods", "DerivedData", "Library", ".venv"]
    }

    enum Agent {
        static let shellTimeout = 60.0
        static let maxShellTimeout = 300.0
        static let maxToolOutput = 6000
        static let maxReplyChars = 220
        /// How often Oppy is sent back to an unfinished plan without making progress.
        static let maxReminders = 3
        /// Older screenshots are dropped from a long task: they are costly and out of date.
        static let maxScreenshots = 2
        static let ignoreReply = "IGNORE"
        static let requestTimeout: TimeInterval = 180
    }

    enum Web {
        static let searchURL = "https://html.duckduckgo.com/html/"
        static let timeout: TimeInterval = 20
        static let maxResults = 8
        static let maxText = 5500
        static let maxHTML = 2_000_000
    }

    enum Typing {
        static let findAttempts = 20
        static let settle: UInt64 = 200_000_000
        static let pasteDelay: UInt64 = 500_000_000
        static let maxElements = 8000
    }

    enum Screen {
        static let maxWidth: CGFloat = 1280
        static let jpegQuality = 0.6
        static let afterClick: UInt64 = 1_200_000_000
    }

    static let checkScreenFlag = "--check-screen"

    enum Panel {
        static let width: CGFloat = 360
        static let height: CGFloat = 340
        static let topMargin: CGFloat = 2
        static let bubbleMaxWidth: CGFloat = 330
    }

    enum Window {
        static let settings = CGSize(width: 600, height: 560)
        static let setup = CGSize(width: 620, height: 640)
    }

    enum Whisper {
        static let binaryName = "whisper-server"
        static let searchPaths = ["/opt/homebrew/bin", "/usr/local/bin"]
        static let startupTimeout = 30.0
        /// Names recognizers often get wrong.
        static let vocabulary = "Oppy, אופי, Spotlight, Claude, ChatGPT, Safari, VS Code, GitHub, Spotify, YouTube, פרומפט, קלוד, ספוטלייט, ספארי, ספוטיפיי."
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

    /// US dollars per million tokens, from the provider's price page.
    enum Prices {
        static let perMillion: [String: (input: Double, cached: Double, output: Double)] = [
            "gpt-5.6-sol": (5, 0.5, 30),
            "gpt-4o": (2.5, 1.25, 10),
        ]
    }

    /// Free choices. All of them accept tools and images.
    enum Free {
        static let local = FreeModel(title: "Gemma 4 on this Mac", service: "Ollama (local)", model: Local.name)
        static let openRouter = FreeModel(title: "Gemma 4 on OpenRouter", service: "OpenRouter", model: "google/gemma-4-31b-it:free")
        static let gemini = FreeModel(title: "Gemini Flash-Lite", service: "Google Gemini", model: "gemini-3.5-flash-lite")
    }

    enum Local {
        typealias Choice = (model: String, size: String, context: Int)
        static let url = "http://localhost:11434"
        static let appIDs = ["com.electron.ollama", "com.ollama.ollama"]
        static let downloadPage = "https://ollama.com/download/mac"
        /// Our copy of the model, with a longer context.
        static let name = "oppy-gemma4"
        static let large: Choice = ("gemma4:12b-it-q4_K_M", "8 GB", 32_768)
        static let small: Choice = ("gemma4:e4b-it-q4_K_M", "6.6 GB", 16_384)
        static let largeMemoryGB = 24
        static let minMemoryGB = 16
        static let checkTimeout = 2.0
        static let downloadTimeout = 600.0
        static let recheck: UInt64 = 3_000_000_000
    }

    enum Presets {
        static let custom = "Custom"
        static let openAIKeys = "https://platform.openai.com/api-keys"
        static let groqKeys = "https://console.groq.com/keys"
        static let llm = [
            ServicePreset(name: "OpenAI", url: "https://api.openai.com/v1", model: "gpt-5.6-sol", keyPage: openAIKeys),
            ServicePreset(name: "Anthropic", url: "https://api.anthropic.com/v1", model: "claude-opus-5-6",
                          keyPage: "https://platform.claude.com/settings/keys"),
            ServicePreset(name: "OpenRouter", url: "https://openrouter.ai/api/v1", model: "openai/gpt-4o",
                          keyPage: "https://openrouter.ai/keys"),
            ServicePreset(name: "Google Gemini", url: "https://generativelanguage.googleapis.com/v1beta/openai",
                          model: "gemini-3.5-flash-lite", keyPage: "https://aistudio.google.com/apikey"),
            ServicePreset(name: "LiteLLM", url: "http://localhost:4000/v1", model: "gpt-4o"),
            ServicePreset(name: "Ollama (local)", url: "http://localhost:11434/v1", model: Local.name),
            ServicePreset(name: "LM Studio (local)", url: "http://localhost:1234/v1", model: ""),
        ]
        static let stt = [
            ServicePreset(name: "OpenAI", url: "https://api.openai.com/v1/audio/transcriptions",
                          model: "whisper-1", keyPage: openAIKeys),
            ServicePreset(name: "Groq", url: "https://api.groq.com/openai/v1/audio/transcriptions",
                          model: "whisper-large-v3-turbo", keyPage: groqKeys),
            ServicePreset(name: "LiteLLM", url: "http://localhost:4000/v1/audio/transcriptions", model: "whisper-1"),
            ServicePreset(name: "speaches (local)", url: "http://localhost:8000/v1/audio/transcriptions",
                          model: "whisper-1"),
        ]
        static let languages: [(code: String, label: String)] = [
            ("", "Automatic"), ("he", "עברית"), ("en", "English"), ("ar", "العربية"), ("ru", "Русский"),
            ("es", "Español"), ("fr", "Français"), ("de", "Deutsch"),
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

        static func duration(_ text: String) -> Double {
            min(maximum, max(minimum, Double(text.count) * perChar))
        }
    }
}
