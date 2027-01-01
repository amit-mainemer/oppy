@preconcurrency import AVFoundation

/// One shared mic engine, so wake word → recording has no gap. Sinks run on main.
@MainActor
final class MicStream {
    static let shared = MicStream()
    typealias Sink = (AVAudioPCMBuffer) -> Void

    nonisolated static let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: K.Audio.sampleRate,
                                                  channels: 1, interleaved: true)!
    private var engine: AVAudioEngine?
    private var sinks: [String: Sink] = [:]

    var isRunning: Bool { engine?.isRunning ?? false }

    private init() {
        // Fires when the input device changes (e.g. AirPods connect); the engine stops itself.
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.sinks.isEmpty, !self.isRunning else { return }
                try? self.startEngine()
            }
        }
    }

    func attach(_ id: String, _ sink: @escaping Sink) throws {
        sinks[id] = sink
        guard !isRunning else { return }
        do { try startEngine() } catch {
            sinks[id] = nil
            throw error
        }
    }

    func detach(_ id: String) {
        sinks[id] = nil
        if sinks.isEmpty { stopEngine() }
    }

    private func startEngine() throws {
        stopEngine()
        let engine = AVAudioEngine()
        try Self.installTap(on: engine.inputNode) { [weak self] buf in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.sinks.values.forEach { $0(buf) } }
            }
        }
        engine.prepare()
        try engine.start()
        self.engine = engine
    }

    private func stopEngine() {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }

    private nonisolated static func installTap(on input: AVAudioInputNode, deliver: @escaping @Sendable (AVAudioPCMBuffer) -> Void) throws {
        let source = input.outputFormat(forBus: 0)
        guard source.sampleRate > 0, source.channelCount > 0,
              let converter = AVAudioConverter(from: source, to: format) else {
            throw WallEError("No microphone input.")
        }
        input.installTap(onBus: 0, bufferSize: 2048, format: source) { buf, _ in
            if let out = convert(buf, converter) { deliver(out) }
        }
    }

    private nonisolated static func convert(_ buf: AVAudioPCMBuffer, _ converter: AVAudioConverter) -> AVAudioPCMBuffer? {
        let capacity = AVAudioFrameCount(Double(buf.frameLength) * K.Audio.sampleRate / buf.format.sampleRate) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        var fed = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if fed { status.pointee = .noDataNow; return nil }
            fed = true
            status.pointee = .haveData
            return buf
        }
        return out.frameLength > 0 ? out : nil
    }
}

extension AVAudioPCMBuffer {
    var samples: [Int16] {
        guard let ch = int16ChannelData else { return [] }
        return Array(UnsafeBufferPointer(start: ch[0], count: Int(frameLength)))
    }

    var rms: Float {
        let s = samples
        let sum = s.reduce(Float(0)) { $0 + (Float($1) / 32768) * (Float($1) / 32768) }
        return sqrt(sum / Float(max(s.count, 1)))
    }
}
