import AVFoundation

@MainActor
final class AudioRecorder {
    var onLevel: ((Float) -> Void)?
    var onAutoStop: (() -> Void)?
    var silenceSeconds = K.Defaults.silenceSeconds

    private static let sinkID = "recorder"
    private var samples: [Int16] = []
    private var heardSpeech = false
    private var fromWake = false
    private var stopFired = false
    private var started = Date()
    private var lastVoice = Date()
    private var deafUntil = Date.distantPast
    private var noiseSum: Float = 0
    private var noiseCount = 0
    private var threshold = K.Audio.minThreshold
    private var openMic = false
    private var openMicFloor = K.Wake.minThreshold
    private var voicedRun = 0

    /// A wake hit carries the audio already spoken, so nothing is lost.
    /// An open mic waits for speech without a time limit.
    func start(after hit: WakeListener.Hit? = nil, openMic: Bool = false) throws {
        prepare(after: hit, openMic: openMic)
        try MicStream.shared.attach(Self.sinkID) { [weak self] in self?.process($0) }
    }

    func prepare(after hit: WakeListener.Hit? = nil, openMic: Bool = false) {
        self.openMic = openMic
        voicedRun = 0
        samples = hit?.preroll ?? []
        fromWake = hit != nil
        heardSpeech = hit?.commandStarted ?? false
        stopFired = false
        started = Date(); lastVoice = Date()
        deafUntil = .distantPast
        noiseSum = 0; noiseCount = 0
        threshold = max(K.Audio.minThreshold, (hit?.noiseFloor ?? 0) * K.Audio.noiseMultiplier)
    }

    var hasSpeech: Bool { heardSpeech }

    /// Keeps our own chirp from counting as speech or background noise.
    func ignoreLevels(for seconds: Double) {
        deafUntil = Date().addingTimeInterval(seconds)
        lastVoice = deafUntil
    }

    /// Returns WAV data, or nil when no speech was detected.
    func stop() -> Data? {
        MicStream.shared.detach(Self.sinkID)
        // A short command can end before the wake word is recognized, so always keep wake audio.
        guard heardSpeech || fromWake, !samples.isEmpty else { return nil }
        return WavEncoder.encode(samples, sampleRate: Int(K.Audio.sampleRate))
    }

    func process(_ buf: AVAudioPCMBuffer) {
        let rms = buf.rms
        if openMic, !heardSpeech { return waitForSpeech(buf, rms: rms) }
        samples.append(contentsOf: buf.samples)
        onLevel?(min(1, rms * 12))
        if shouldStop(rms: rms) { onAutoStop?() }
    }

    private func waitForSpeech(_ buf: AVAudioPCMBuffer, rms: Float) {
        guard Date() >= deafUntil else { return }
        samples.append(contentsOf: buf.samples)
        let keep = Int(K.Audio.openMicPreroll * K.Audio.sampleRate)
        if samples.count > keep { samples.removeFirst(samples.count - keep) }
        threshold = max(K.Audio.minThreshold, openMicFloor * K.Audio.noiseMultiplier)
        openMicFloor = rms < openMicFloor ? openMicFloor * 0.9 + rms * 0.1 : min(K.Wake.maxFloor, openMicFloor * 1.002)
        // A single loud buffer is a click or a key press, not speech.
        voicedRun = rms > threshold ? voicedRun + 1 : 0
        guard voicedRun >= K.Audio.openMicVoicedBuffers else { return }
        heardSpeech = true
        started = Date(); lastVoice = Date()
        onLevel?(min(1, rms * 12))
    }

    private func shouldStop(rms: Float) -> Bool {
        let now = Date()
        guard now >= deafUntil else { return false }
        let elapsed = now.timeIntervalSince(max(started, deafUntil))
        // After a wake hit the user is already talking; the listener measured the noise floor.
        if !fromWake, !openMic, elapsed < K.Audio.calibrationSeconds {
            noiseSum += rms; noiseCount += 1
            threshold = max(K.Audio.minThreshold, noiseSum / Float(noiseCount) * K.Audio.noiseMultiplier)
            return false
        }
        if rms > threshold { heardSpeech = true; lastVoice = now }
        let timeout = fromWake ? K.Audio.wakeNoSpeechTimeout : K.Audio.noSpeechTimeout
        let done = (heardSpeech && now.timeIntervalSince(lastVoice) > silenceSeconds)
            || (!heardSpeech && elapsed > timeout)
            || elapsed > K.Audio.maxDuration
        guard done, !stopFired else { return false }
        stopFired = true
        return true
    }
}
