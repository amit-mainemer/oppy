import AppKit
import Carbon

@MainActor
final class AppController: ObservableObject, AgentUI {
    static let shared = AppController()

    @Published private(set) var mood: Mood = .idle { didSet { updateEscape() } }
    @Published private(set) var bubble: String?
    @Published private(set) var heard: String?
    @Published private(set) var confirmText: String?
    @Published private(set) var level: Float = 0
    @Published var typing = false
    @Published var draft = ""

    private let recorder = AudioRecorder()
    private let agent = Agent()
    private var task: Task<Void, Never>?
    private var confirmCont: CheckedContinuation<Bool, Never>?
    private var idleWork: DispatchWorkItem?

    private init() {
        recorder.onLevel = { [weak self] in self?.level = $0 }
        recorder.onAutoStop = { [weak self] in self?.finishListening() }
    }

    // MARK: - Entry points

    func primaryAction() {
        if mood == .listening { finishListening() }
        else if mood.isBusy { cancel() }
        else { startListening() }
    }

    func startTyping() {
        guard !mood.isBusy else { return }
        if mood == .listening { _ = recorder.stop() }
        idleWork?.cancel()
        heard = nil
        bubble = nil
        mood = .idle
        typing = true
    }

    func submitTyped() {
        let text = draft.trimmed
        typing = false
        draft = ""
        guard !text.isEmpty else { return }
        heard = text
        task = Task { await runAgent(text) }
    }

    func cancel() {
        task?.cancel()
        task = nil
        answerConfirm(false)
        if mood == .listening { _ = recorder.stop() }
        typing = false
        show(.idle, "Cancelled.", linger: K.Linger.short)
    }

    func greet() {
        show(.success, "Hi! \(AppSettings.shared.hotkey.label) to talk.", linger: K.Linger.maximum)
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
            do {
                recorder.silenceSeconds = AppSettings.shared.silenceSeconds
                try recorder.start()
                heard = nil
                mood = .listening
                bubble = "Listening…"
            } catch {
                show(.error, error.localizedDescription)
            }
        }
    }

    private func finishListening() {
        guard mood == .listening else { return }
        let wav = recorder.stop()
        level = 0
        guard let wav else { return show(.idle, "Didn't catch that.", linger: K.Linger.short) }
        mood = .transcribing
        bubble = "…"
        task = Task {
            do {
                let text = try await Transcriber.transcribe(wav)
                try Task.checkCancellation()
                guard !text.isEmpty else { return show(.idle, "Didn't catch that.", linger: K.Linger.short) }
                heard = text
                await runAgent(text)
            } catch is CancellationError {
            } catch {
                show(.error, error.localizedDescription)
            }
        }
    }

    private func runAgent(_ text: String) async {
        mood = .thinking
        bubble = "Thinking…"
        do {
            let reply = try await agent.run(text, ui: self)
            show(.success, reply)
        } catch is CancellationError {
        } catch {
            if !Task.isCancelled { show(.error, error.localizedDescription) }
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
        let auto = m == .error ? K.Linger.error
            : min(K.Linger.maximum, max(K.Linger.minimum, Double(text?.count ?? 0) * K.Linger.perChar))
        scheduleIdle(after: linger ?? auto)
    }

    private func scheduleIdle(after secs: Double) {
        idleWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.mood.isBusy, self.mood != .listening, !self.typing else { return }
            self.mood = .idle
            self.bubble = nil
            self.heard = nil
        }
        idleWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + secs, execute: work)
    }

    private func updateEscape() {
        let hk = HotKeys.shared
        if mood.wantsEscape, !hk.isRegistered(K.HotKeyID.escape) {
            hk.register(K.HotKeyID.escape, keyCode: UInt32(kVK_Escape), modifiers: 0) { [weak self] in
                self?.cancel()
            }
        } else if !mood.wantsEscape {
            hk.unregister(K.HotKeyID.escape)
        }
    }
}
