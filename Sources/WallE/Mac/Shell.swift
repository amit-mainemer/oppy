import Foundation

enum Shell {
    struct Result {
        let code: Int32
        let output: String
        var summary: String { "exit \(code)\n\(output.trimmed.clipped(K.Agent.maxToolOutput))" }
    }

    private final class Buffer: @unchecked Sendable {
        private var data = Data()
        private let lock = NSLock()
        func append(_ d: Data) { lock.withLock { data.append(d) } }
        var string: String { lock.withLock { String(decoding: data, as: UTF8.self) } }
    }

    static func zsh(_ command: String, timeout: Double = K.Agent.shellTimeout) async -> Result {
        await run("/bin/zsh", ["-lc", command], timeout: timeout)
    }

    static func run(_ exe: String, _ args: [String], timeout: Double = K.Agent.shellTimeout) async -> Result {
        guard !Task.isCancelled else { return Result(code: -1, output: "Cancelled.") }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        p.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        p.standardInput = FileHandle.nullDevice
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin")
        p.environment = env
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        let buffer = Buffer()
        pipe.fileHandleForReading.readabilityHandler = { h in
            let d = h.availableData
            if !d.isEmpty { buffer.append(d) }
        }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (cont: CheckedContinuation<Result, Never>) in
                p.terminationHandler = { proc in
                    DispatchQueue.global().asyncAfter(deadline: .now() + 0.05) {
                        pipe.fileHandleForReading.readabilityHandler = nil
                        cont.resume(returning: Result(code: proc.terminationStatus, output: buffer.string))
                    }
                }
                do {
                    try p.run()
                } catch {
                    pipe.fileHandleForReading.readabilityHandler = nil
                    cont.resume(returning: Result(code: -1, output: error.localizedDescription))
                    return
                }
                let limit = min(max(timeout, 1), K.Agent.maxShellTimeout)
                DispatchQueue.global().asyncAfter(deadline: .now() + limit) {
                    if p.isRunning { p.terminate() }
                }
            }
        } onCancel: {
            if p.isRunning { p.terminate() }
        }
    }
}
