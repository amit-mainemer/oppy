import AVFoundation

final class AudioRecorder {
    var onLevel: ((Float) -> Void)?
    var onAutoStop: (() -> Void)?
    var silenceSeconds = K.Defaults.silenceSeconds

    private let engine = AVAudioEngine()
    private let target = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: K.Audio.sampleRate,
                                       channels: 1, interleaved: true)!
    private let lock = NSLock()
    private var converter: AVAudioConverter?
    private var samples: [Int16] = []
    private var heardSpeech = false
    private var stopFired = false
    private var started = Date()
    private var lastVoice = Date()
    private var noiseSum: Float = 0
    private var noiseCount = 0
    private var threshold = K.Audio.minThreshold

    func start() throws {
        lock.withLock {
            samples.removeAll()
            heardSpeech = false; stopFired = false
            started = Date(); lastVoice = Date()
            noiseSum = 0; noiseCount = 0; threshold = K.Audio.minThreshold
        }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else { throw WallEError("No microphone input.") }
        converter = AVAudioConverter(from: format, to: target)
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buf, _ in
            self?.process(buf)
        }
        engine.prepare()
        try engine.start()
    }

    /// Returns WAV data, or nil when no speech was detected.
    func stop() -> Data? {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        return lock.withLock {
            guard heardSpeech, !samples.isEmpty else { return nil }
            return WavEncoder.encode(samples, sampleRate: Int(K.Audio.sampleRate))
        }
    }

    private func process(_ buf: AVAudioPCMBuffer) {
        guard let converter else { return }
        let capacity = AVAudioFrameCount(Double(buf.frameLength) * K.Audio.sampleRate / buf.format.sampleRate) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
        var fed = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if fed { status.pointee = .noDataNow; return nil }
            fed = true
            status.pointee = .haveData
            return buf
        }
        guard let ch = out.int16ChannelData, out.frameLength > 0 else { return }
        let chunk = UnsafeBufferPointer(start: ch[0], count: Int(out.frameLength))
        let rms = Self.rms(chunk)
        let shouldStop = lock.withLock { () -> Bool in
            samples.append(contentsOf: chunk)
            return update(rms: rms)
        }
        DispatchQueue.main.async { [weak self] in
            self?.onLevel?(min(1, rms * 12))
            if shouldStop { self?.onAutoStop?() }
        }
    }

    private func update(rms: Float) -> Bool {
        let now = Date()
        let elapsed = now.timeIntervalSince(started)
        if elapsed < K.Audio.calibrationSeconds {
            noiseSum += rms; noiseCount += 1
            threshold = max(K.Audio.minThreshold, noiseSum / Float(noiseCount) * K.Audio.noiseMultiplier)
            return false
        }
        if rms > threshold { heardSpeech = true; lastVoice = now }
        let done = (heardSpeech && now.timeIntervalSince(lastVoice) > silenceSeconds)
            || (!heardSpeech && elapsed > K.Audio.noSpeechTimeout)
            || elapsed > K.Audio.maxDuration
        guard done, !stopFired else { return false }
        stopFired = true
        return true
    }

    private static func rms(_ buf: UnsafeBufferPointer<Int16>) -> Float {
        var sum: Float = 0
        for s in buf { let f = Float(s) / 32768; sum += f * f }
        return sqrt(sum / Float(max(buf.count, 1)))
    }
}
