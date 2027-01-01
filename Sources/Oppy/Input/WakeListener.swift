import AVFoundation
import Speech

/// Waits for "Hey Oppy" using Apple's on-device recognizer. Audio never leaves the Mac here.
@MainActor
final class WakeListener {
    struct Hit {
        let preroll: [Int16]
        let noiseFloor: Float
        let commandStarted: Bool
    }

    var onWake: ((Hit) -> Void)?
    var onProblem: ((String) -> Void)?

    private static let sinkID = "wake"
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: K.Wake.locale))
    private var active = false
    private var generation = 0
    private var ring: [AVAudioPCMBuffer] = []
    private var ringFrames = 0
    private var noiseFloor = K.Wake.minThreshold
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var sessionStart = Date()
    private var lastVoice = Date()
    private var errors = 0

    var isRunning: Bool { active && MicStream.shared.isRunning }

    func start() throws {
        stop()
        guard let recognizer, recognizer.supportsOnDeviceRecognition else {
            throw OppyError("On-device speech recognition isn't available on this Mac.")
        }
        try MicStream.shared.attach(Self.sinkID) { [weak self] in self?.process($0) }
        active = true
    }

    func stop() {
        guard active else { return }
        active = false
        generation += 1
        task?.cancel()
        task = nil
        request = nil
        ring.removeAll()
        ringFrames = 0
        MicStream.shared.detach(Self.sinkID)
    }

    private func process(_ buf: AVAudioPCMBuffer) {
        remember(buf)
        let now = Date(), rms = buf.rms
        let voiced = rms > max(K.Wake.minThreshold, noiseFloor * K.Wake.noiseMultiplier)
        // Falls fast, rises slowly, so speech doesn't count as background noise.
        noiseFloor = rms < noiseFloor ? noiseFloor * 0.9 + rms * 0.1 : min(K.Wake.maxFloor, noiseFloor * 1.002)
        if voiced { lastVoice = now }

        // Recognition only runs while someone is talking; that keeps idle CPU low.
        guard let request else {
            if voiced { openSession() }
            return
        }
        request.append(buf)
        if now.timeIntervalSince(lastVoice) > K.Wake.silenceSeconds
            || now.timeIntervalSince(sessionStart) > K.Wake.maxSession {
            request.endAudio()
            self.request = nil
        }
    }

    private func remember(_ buf: AVAudioPCMBuffer) {
        ring.append(buf)
        ringFrames += Int(buf.frameLength)
        let limit = Int(K.Wake.prerollSeconds * K.Audio.sampleRate)
        while let first = ring.first, ringFrames - Int(first.frameLength) >= limit {
            ringFrames -= Int(first.frameLength)
            ring.removeFirst()
        }
    }

    private func openSession() {
        task?.cancel()
        generation += 1
        let id = generation
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.requiresOnDeviceRecognition = true
        req.shouldReportPartialResults = true
        req.contextualStrings = K.Wake.phrases
        ring.forEach(req.append)
        request = req
        sessionStart = Date()
        task = recognizer?.recognitionTask(with: req) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let message = error?.localizedDescription
            let code = (error as NSError?)?.code
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.handle(id, text: text, errorCode: code, message: message) }
            }
        }
    }

    private func handle(_ id: Int, text: String?, errorCode: Int?, message: String?) {
        guard active, id == generation else { return }
        if let text, let r = WakeWord.range(in: text) {
            errors = 0
            onWake?(Hit(preroll: ring.flatMap(\.samples), noiseFloor: noiseFloor,
                        commandStarted: WakeWord.hasCommand(after: r, in: text)))
            return
        }
        if text != nil { errors = 0 }
        guard let errorCode else { return }
        request = nil
        // 1110 = no speech found, which is normal for background noise.
        guard errorCode != 1110 else { return }
        errors += 1
        if errors >= K.Wake.maxErrors {
            errors = 0
            stop()
            onProblem?(message ?? "Speech recognition failed.")
        }
    }
}
