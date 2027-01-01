import XCTest
@testable import Oppy

final class OldDataTests: XCTestCase {
    func testMovesEverythingOnceAndKeepsNewerFiles() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("oppy-\(UUID().uuidString)")
        let suite = "oppy-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { try? fm.removeItem(at: base); defaults.removePersistentDomain(forName: suite) }
        func write(_ path: String, _ text: String) throws {
            let url = base.appendingPathComponent(path)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
        func read(_ path: String) -> String? { try? String(contentsOf: base.appendingPathComponent(path), encoding: .utf8) }

        try write("WallE/memory/transcripts/WallE 2027-01-01.txt", "log")
        try write("WallE/models/a.bin", "model")
        try write("WallE/usage.json", "old")
        try write("Oppy/usage.json", "new")
        defaults.set(base.path + "/WallE/models/a.bin", forKey: K.Keys.whisperModelPath)
        OldData.move(in: base, defaults: defaults)

        XCTAssertEqual(read("Oppy/memory/transcripts/Oppy 2027-01-01.txt"), "log")
        XCTAssertEqual(defaults.string(forKey: K.Keys.whisperModelPath), base.path + "/Oppy/models/a.bin")
        XCTAssertEqual(read("Oppy/usage.json"), "new")
        XCTAssertEqual(read("WallE/usage.json"), "old")
    }
}
