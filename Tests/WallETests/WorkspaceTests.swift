import XCTest
@testable import WallE

final class WorkspaceTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("walle-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func testEditNeedsUniqueMatch() throws {
        let f = dir.appendingPathComponent("a.txt")
        try Files.write("one two one", to: f)
        XCTAssertThrowsError(try Files.edit(f, old: "one", new: "x"))
        XCTAssertThrowsError(try Files.edit(f, old: "zzz", new: "x"))
        try Files.edit(f, old: "two", new: "2")
        XCTAssertEqual(try String(contentsOf: f, encoding: .utf8), "one 2 one")
    }

    func testReadPages() throws {
        let f = dir.appendingPathComponent("b.txt")
        try Files.write((1...10).map { "line \($0)" }.joined(separator: "\n"), to: f)
        let out = try Files.read(f, from: 3, count: 2)
        XCTAssertTrue(out.hasPrefix("3\tline 3\n4\tline 4"))
        XCTAssertTrue(out.contains("lines 3-4 of 10"))
    }

    func testCSVQuotesAndNeverOverwrites() throws {
        XCTAssertEqual(Files.csv([["שם", "a,b"], ["say \"hi\"", "x\r\ny"]]), "שם,\"a,b\"\n\"say \"\"hi\"\"\",\"x\r\ny\"\n")
        let a = try Files.writeCSV([["x"]], name: "plan", folder: dir, bom: false)
        let b = try Files.writeCSV([["y"]], name: "plan.csv", folder: dir, bom: false)
        XCTAssertEqual([a, b].map(\.lastPathComponent), ["plan.csv", "plan 2.csv"])
    }

    func testSearch() async throws {
        try Files.write("needle here", to: dir.appendingPathComponent("src/c.swift"))
        try Files.write("needle", to: dir.appendingPathComponent("node_modules/d.js"))
        let text = await Files.search("NEEDLE", in: dir, names: false)
        XCTAssertTrue(text.contains("c.swift:1:needle here"))
        XCTAssertFalse(text.contains("d.js"))
        let names = await Files.search("c.sw", in: dir, names: true)
        XCTAssertTrue(names.hasSuffix("src/c.swift"), names)
    }

    func testSpotlightPaths() {
        let out = "2027-01-01 mdfind[1] Loading\n/Users/a/plan.txt\n/Users/a/x/node_modules/plan.js\n"
        XCTAssertEqual(Spotlight.paths(out), ["/Users/a/plan.txt"])
    }

    func testSensitivePaths() {
        for p in ["~/.ssh/config", "~/.zshrc", "~/x/.env", "~/x/.env.local", "~/x/.git/config", "/etc/hosts"] {
            XCTAssertTrue(Risk.isSensitive(Files.url(p)), p)
        }
        XCTAssertFalse(Risk.isSensitive(Files.url("~/Projects/app/main.swift")))
    }
}
