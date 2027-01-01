import AVFoundation
import XCTest
@testable import WallE

@MainActor
final class OpenMicTests: XCTestCase {
    private func buffer(_ level: Float) -> AVAudioPCMBuffer {
        let b = AVAudioPCMBuffer(pcmFormat: MicStream.format, frameCapacity: 743)!
        b.frameLength = 743
        for i in 0..<743 { b.int16ChannelData![0][i] = Int16((i % 2 == 0 ? level : -level) * 32767) }
        return b
    }

    func testWaitsThroughSilenceAndClicksThenStopsAfterSpeech() async throws {
        let rec = AudioRecorder()
        rec.silenceSeconds = 0.1
        var stops = 0
        rec.onAutoStop = { stops += 1 }
        rec.prepare(openMic: true)
        for i in 0..<2000 { rec.process(buffer(i % 50 == 0 ? 0.3 : 0.001)) }
        XCTAssertFalse(rec.hasSpeech)
        XCTAssertEqual(stops, 0)

        for _ in 0..<10 { rec.process(buffer(0.1)) }
        XCTAssertTrue(rec.hasSpeech)
        try await Task.sleep(nanoseconds: 150_000_000)
        rec.process(buffer(0.001))
        XCTAssertEqual(stops, 1)
        // Keeps one second of lead-in, not the whole wait.
        XCTAssertLessThan(rec.stop()?.count ?? .max, 60_000)
    }

    func testIgnoresOwnChirp() {
        let rec = AudioRecorder()
        rec.prepare(openMic: true)
        rec.ignoreLevels(for: 5)
        for _ in 0..<10 { rec.process(buffer(0.3)) }
        XCTAssertFalse(rec.hasSpeech)
        XCTAssertNil(rec.stop())
    }
}
