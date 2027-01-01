import AppKit

/// Tiny synthesized chirps, so no audio files are bundled.
@MainActor
enum RobotSounds {
    enum Cue: CaseIterable {
        case wake, reply, error, work
    }

    /// A glide between two pitches; zero pitch is a pause.
    struct Note {
        let from: Double
        let to: Double
        let seconds: Double
    }

    // NSSound stops if it is released while playing.
    private static var current: NSSound?

    /// Returns how long the sound lasts, so the recorder can ignore it.
    @discardableResult
    static func play(_ cue: Cue) -> Double {
        guard AppSettings.shared.soundsEnabled else { return 0 }
        let notes = variants(cue).randomElement() ?? []
        current?.stop()
        current = NSSound(data: WavEncoder.encode(render(notes), sampleRate: Int(K.Sound.sampleRate)))
        current?.volume = cue == .work ? K.Sound.workVolume : K.Sound.volume
        current?.play()
        return duration(notes)
    }

    private static var workTimer: Timer?

    /// An occasional blip during long work, whenever `working` says so.
    static func startWork(while working: @escaping @MainActor () -> Bool) {
        stopWork()
        workTimer = Timer.scheduledTimer(withTimeInterval: K.Sound.workInterval, repeats: true) { _ in
            MainActor.assumeIsolated { if working() { play(.work) } }
        }
    }

    static func stopWork() {
        workTimer?.invalidate()
        workTimer = nil
    }

    nonisolated static func duration(_ notes: [Note]) -> Double { notes.reduce(0) { $0 + $1.seconds } }

    nonisolated static func variants(_ cue: Cue) -> [[Note]] {
        let gap = Note(from: 0, to: 0, seconds: 0.03)
        switch cue {
        case .wake:
            return [[Note(from: 520, to: 780, seconds: 0.08), gap, Note(from: 880, to: 1320, seconds: 0.11)]]
        case .reply:
            return [
                [Note(from: 990, to: 1180, seconds: 0.07), gap, Note(from: 780, to: 820, seconds: 0.06), gap,
                 Note(from: 1180, to: 1560, seconds: 0.13)],
                [Note(from: 700, to: 1050, seconds: 0.1), gap, Note(from: 1400, to: 1250, seconds: 0.14)],
            ]
        case .error:
            return [[Note(from: 520, to: 440, seconds: 0.12), gap, Note(from: 390, to: 240, seconds: 0.2)]]
        case .work:
            return [
                [Note(from: 620, to: 700, seconds: 0.05), gap, Note(from: 760, to: 700, seconds: 0.05)],
                [Note(from: 480, to: 640, seconds: 0.09)],
                [Note(from: 820, to: 820, seconds: 0.04), gap, Note(from: 660, to: 560, seconds: 0.08)],
            ]
        }
    }

    nonisolated static func render(_ notes: [Note]) -> [Int16] {
        var out: [Int16] = []
        var phase = 0.0
        for n in notes {
            let count = Int(n.seconds * K.Sound.sampleRate)
            for i in 0..<count {
                let p = Double(i) / Double(count)
                phase += 2 * .pi * (n.from + (n.to - n.from) * p) / K.Sound.sampleRate
                // Odd harmonics give a soft, hollow robot tone; the sine envelope avoids clicks.
                let wave = (sin(phase) + sin(3 * phase) / 5 + sin(5 * phase) / 12) / 1.3
                out.append(n.from == 0 ? 0 : Int16(wave * sin(.pi * p) * 0.8 * Double(Int16.max)))
            }
        }
        return out
    }
}
