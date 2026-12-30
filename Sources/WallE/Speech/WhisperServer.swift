import Darwin
import Foundation

enum WhisperLocator {
    static var binary: URL? {
        var candidates: [URL] = []
        if let res = Bundle.main.resourceURL {
            candidates.append(res.appendingPathComponent("bin/\(K.Whisper.binaryName)"))
        }
        candidates += K.Whisper.searchPaths.map { URL(fileURLWithPath: "\($0)/\(K.Whisper.binaryName)") }
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    static var isBundled: Bool { binary?.path.hasPrefix(Bundle.main.bundlePath) ?? false }

    static var modelsDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("\(K.appName)/models", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var models: [URL] {
        var dirs = [modelsDir]
        if let res = Bundle.main.resourceURL { dirs.insert(res.appendingPathComponent("models"), at: 0) }
        return dirs.flatMap { dir in
            ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension == "bin" }
        }
    }

    static func model(preferred: String) -> URL? {
        if !preferred.isEmpty, FileManager.default.fileExists(atPath: preferred) {
            return URL(fileURLWithPath: preferred)
        }
        return models.first
    }
}

@MainActor
final class WhisperServer {
    static let shared = WhisperServer()
    private var process: Process?
    private var port = 0
    private var modelPath: String?

    private var baseURL: URL { URL(string: "http://127.0.0.1:\(port)")! }

    func ensureRunning() async throws -> URL {
        guard let bin = WhisperLocator.binary else {
            throw WallEError("whisper.cpp not found. Use the full build, `brew install whisper-cpp`, or an endpoint.")
        }
        guard let model = WhisperLocator.model(preferred: AppSettings.shared.whisperModelPath) else {
            throw WallEError("No Whisper model. Download one in Settings → Speech.")
        }
        if let p = process, p.isRunning, modelPath == model.path { return baseURL }
        stop()
        port = Self.freePort()
        let p = Process()
        p.executableURL = bin
        let threads = max(2, ProcessInfo.processInfo.activeProcessorCount / 2)
        p.arguments = ["-m", model.path, "--host", "127.0.0.1", "--port", "\(port)", "-t", "\(threads)"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        process = p
        modelPath = model.path
        let deadline = Date().addingTimeInterval(K.Whisper.startupTimeout)
        while Date() < deadline {
            if await isReady() { return baseURL }
            guard p.isRunning else { break }
            try await Task.sleep(nanoseconds: 200_000_000)
        }
        stop()
        throw WallEError("Whisper server failed to start.")
    }

    func stop() {
        if let p = process, p.isRunning { p.terminate() }
        process = nil
        modelPath = nil
    }

    private func isReady() async -> Bool {
        var req = URLRequest(url: baseURL, timeoutInterval: 1)
        req.httpMethod = "GET"
        let code = try? await (URLSession.shared.data(for: req).1 as? HTTPURLResponse)?.statusCode
        return code != nil
    }

    private static func freePort() -> Int {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        var len = socklen_t(MemoryLayout<sockaddr_in>.size)
        let ok = withUnsafeMutablePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, len) == 0 && getsockname(fd, $0, &len) == 0
            }
        }
        let port = Int(UInt16(bigEndian: addr.sin_port))
        return ok && port > 0 ? port : Int.random(in: 18_000...19_000)
    }
}
