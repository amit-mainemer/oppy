import AppKit
import Carbon

@MainActor
final class AppController: ObservableObject, AgentUI {
    static let shared = AppController()

    @Published private(set) var mood: Mood = .idle { didSet { updateEscape(); syncWake() } }
    @Published private(set) var bubble: String?
    @Published private(set) var confirmText: String?
    @Published private(set) var level: Float = 0
    @Published private(set) var wakeProblem: String?
    @Published var typing = false { didSet { syncWake() } }
    @Published var draft = ""

    private let recorder = AudioRecorder()
    private let wake = WakeListener()
    private let agent = Agent(memory: .shared)
    private var fromWake = false
    private var suspended = false
    private var wakeTimer: Timer?
    /// True from the first spoken command until "bye Wall-E" or Stop.
    private var conversing = false
    private var openMic = false
    private var wakeBlocker: String?
    private var task: Task<Void, Never>?
    private var confirmCont: CheckedContinuation<Bool, Never>?
    private var idleWork: DispatchWorkItem?

    private init() {
        recorder.onLevel = { [weak self] in self?.level = $0 }
        recorder.onAutoStop = { [weak self] in self?.finishListening() }
        wake.onWake = { [weak self] in self?.heardWakeWord($0) }
        wake.onProblem = { [weak self] in self?.wakeProblem = $0 }
    }

    // MARK: - Entry points

    func primaryAction() {
        if mood == .listening { openMic && !recorder.hasSpeech ? cancel() : finishListening() }
        else if mood.isBusy { cancel() }
        else { startListening() }
    }

    func startTyping() {
        guard !mood.isBusy else { return }
        if mood == .listening { _ = recorder.stop() }
        idleWork?.cancel()
        conversing = false
        bubble = nil
        mood = .idle
        typing = true
    }

    func submitTyped() {
        let text = draft.trimmed
        typing = false
        draft = ""
        guard !text.isEmpty else { return }
        task = Task { await runAgent(text) }
    }

    func cancel() {
        guard mood.wantsEscape || typing else { return }
        task?.cancel()
        task = nil
        answerConfirm(false)
        if mood == .listening { _ = recorder.stop() }
        typing = false
        conversing = false
        show(.idle, "Stopped.", linger: K.Linger.short)
    }

    func greet() {
        let key = AppSettings.shared.hotkey.label
        let hint = wake.isRunning ? "Hi! Say “Wall-E” or press \(key)." : "Hi! \(key) to talk."
        show(.success, hint, linger: K.Linger.maximum)
    }

    // MARK: - Wake word

    /// The timer picks up newly granted permissions and recovers after mic changes.
    func startWakeWord() {
        wakeTimer = Timer.scheduledTimer(withTimeInterval: K.Wake.retryInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncWake() }
        }
        syncWake()
    }

    /// An update can void earlier grants, so ask again instead of silently not listening.
    func requestWakeAccess() async {
        guard AppSettings.shared.wakeEnabled, UserDefaults.standard.bool(forKey: K.Keys.didSetup),
              Permissions.wakeBlocker != nil else { return }
        _ = await Permissions.requestMic()
        _ = await Permissions.requestSpeech()
        syncWake()
        guard !mood.isBusy, mood != .listening, !typing else { return }
        if let wakeBlocker { show(.error, wakeBlocker) } else { greet() }
    }

    /// Stops listening while the screen is locked, so nobody can command a locked Mac.
    func suspendWake(_ on: Bool) {
        suspended = on
        if on { mood == .listening ? cancel() : (conversing = false) }
        syncWake()
    }

    func syncWake() {
        let enabled = AppSettings.shared.wakeEnabled
        if !enabled { wakeProblem = nil }
        let blocker = enabled ? Permissions.wakeBlocker : nil
        if blocker != wakeBlocker {
            wakeBlocker = blocker
            wakeProblem = blocker
        }
        let want = enabled && !suspended && !typing && !mood.isBusy && mood != .listening && blocker == nil
        guard want != wake.isRunning else { return }
        guard want else { return wake.stop() }
        do { try wake.start() } catch { wakeProblem = error.localizedDescription }
    }

    private func heardWakeWord(_ hit: WakeListener.Hit) {
        guard !mood.isBusy, mood != .listening, !typing else { return }
        wakeProblem = nil
        beginRecording(after: hit)
    }

    // MARK: - Listening

    private func startListening() {
        typing = false
        idleWork?.cancel()
        Task {
            guard await Permissions.requestMic() else {
                show(.error, "Microphone access denied.")
                return
            }
            beginRecording()
        }
    }

    private func beginRecording(after hit: WakeListener.Hit? = nil) {
        idleWork?.cancel()
        do {
            recorder.silenceSeconds = AppSettings.shared.silenceSeconds
            openMic = false
            conversing = AppSettings.shared.keepListening
            try recorder.start(after: hit)
            let chirp = RobotSounds.play(.wake)
            if chirp > 0 { recorder.ignoreLevels(for: chirp + K.Sound.echoTail) }
            fromWake = hit != nil
            mood = .listening
            bubble = "Listening…"
        } catch {
            show(.error, error.localizedDescription)
        }
    }

    private func finishListening() {
        guard mood == .listening else { return }
        let wav = recorder.stop()
        level = 0
        let followUp = openMic
        guard let wav else { return missed(followUp) }
        mood = .transcribing
        bubble = "…"
        task = Task {
            do {
                let raw = try await Transcriber.transcribe(wav)
                try Task.checkCancellation()
                MemoryStore.shared.transcript.add(.heard, raw.isEmpty ? "(nothing)" : raw)
                if WakeWord.isGoodbye(raw) { return sayGoodbye() }
                let text = followUp ? WakeWord.command(in: raw, searchPrefix: K.Wake.followUpPrefix)
                    : fromWake ? WakeWord.command(in: raw) : raw
                guard !text.isEmpty, !(followUp && WakeWord.isNoise(text)) else { return missed(followUp) }
                await runAgent(text, followUp: followUp)
            } catch is CancellationError {
            } catch {
                conversing = false
                show(.error, error.localizedDescription)
            }
        }
    }

    // MARK: - Conversation

    /// Opens the mic again after a reply, keeping the reply on screen for a while.
    private func listenAgain(after reply: String? = nil, cue: RobotSounds.Cue? = nil) {
        RobotSounds.stopWork()
        idleWork?.cancel()
        do {
            recorder.silenceSeconds = AppSettings.shared.silenceSeconds
            try recorder.start(openMic: true)
            if let cue { recorder.ignoreLevels(for: RobotSounds.play(cue) + K.Sound.echoTail) }
            openMic = true
            fromWake = false
            mood = .listening
            bubble = reply ?? "Listening…"
            guard let reply else { return }
            let work = DispatchWorkItem { [weak self] in
                if self?.mood == .listening { self?.bubble = "Listening…" }
            }
            idleWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + K.Linger.duration(reply), execute: work)
        } catch {
            conversing = false
            show(.error, error.localizedDescription)
        }
    }

    private func missed(_ followUp: Bool) {
        if followUp, conversing { return listenAgain() }
        conversing = false
        show(.idle, "Didn't catch that.", linger: K.Linger.short)
    }

    private func sayGoodbye() {
        conversing = false
        show(.success, "Bye!", linger: K.Linger.short)
    }

    private func runAgent(_ text: String, followUp: Bool = false) async {
        mood = .thinking
        bubble = "Thinking…"
        RobotSounds.startWork { [weak self] in self?.mood == .thinking || self?.mood == .working }
        do {
            let reply = try await agent.run(text, ui: self, openMic: followUp)
            try Task.checkCancellation()
            if conversing { reply == K.Agent.ignoreReply ? listenAgain() : listenAgain(after: reply, cue: .reply) }
            else if reply == K.Agent.ignoreReply { show(.idle, nil) }
            else { show(.success, reply) }
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            if conversing { listenAgain(after: error.localizedDescription, cue: .error) }
            else { show(.error, error.localizedDescription) }
        }
    }

    // MARK: - AgentUI

    func thinking() {
        mood = .thinking
        bubble = "Thinking…"
    }

    func status(_ text: String) {
        mood = .working
        bubble = text.clipped(120)
    }

    func confirm(_ action: String) async -> Bool {
        mood = .asking
        confirmText = action.clipped(400)
        let ok = await withCheckedContinuation { confirmCont = $0 }
        confirmText = nil
        if mood == .asking { mood = .working }
        return ok
    }

    func answerConfirm(_ ok: Bool) {
        confirmCont?.resume(returning: ok)
        confirmCont = nil
    }

    // MARK: - Helpers

    private func show(_ m: Mood, _ text: String?, linger: Double? = nil) {
        mood = m
        bubble = text
        confirmText = nil
        RobotSounds.stopWork()
        if m == .success { RobotSounds.play(.reply) } else if m == .error { RobotSounds.play(.error) }
        scheduleIdle(after: linger ?? (m == .error ? K.Linger.error : K.Linger.duration(text ?? "")))
    }

    private func scheduleIdle(after secs: Double) {
        idleWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.mood.isBusy, self.mood != .listening, !self.typing else { return }
            self.mood = .idle
            self.bubble = nil
        }
        idleWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + secs, execute: work)
    }

    private func updateEscape() {
        let hk = HotKeys.shared
        // An open mic can last for hours, so it must not take Esc away from other apps.
        let wants = mood.wantsEscape && !(mood == .listening && openMic)
        if wants, !hk.isRegistered(K.HotKeyID.escape) {
            hk.register(K.HotKeyID.escape, keyCode: UInt32(kVK_Escape), modifiers: 0) { [weak self] in
                self?.cancel()
            }
        } else if !wants {
            hk.unregister(K.HotKeyID.escape)
        }
    }
}
