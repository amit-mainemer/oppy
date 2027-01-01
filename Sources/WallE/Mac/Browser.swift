import AppKit

enum Browser {
    private static let safari = "com.apple.Safari"
    private static let chromium = ["com.google.Chrome", "com.brave.Browser", "com.microsoft.edgemac", "company.thebrowser.Browser"]

    /// Title, URL and visible text of the front tab.
    static func readPage() async throws -> String {
        let known = [safari] + chromium
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let running = NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier)
        guard let id = known.first(where: { $0 == front }) ?? known.first(where: running.contains) else {
            throw WallEError("No supported browser is open.")
        }
        let isSafari = id == safari
        let tab = isSafari ? "current tab of front window" : "active tab of front window"
        let title = isSafari ? "name" : "title"
        let info = await script("tell application id \"\(id)\" to return (\(title) of \(tab)) & linefeed & (URL of \(tab))")
        guard info.code == 0 else { throw WallEError("Can't read the browser: \(info.output.trimmed.clipped(200))") }

        let body = isSafari
            ? await script("tell application id \"\(id)\" to return text of \(tab)")
            : await script("tell application id \"\(id)\" to execute \(tab) javascript \"document.body.innerText\"")
        guard body.code == 0 else {
            return info.output.trimmed + "\n\nPage text unavailable. In Chrome-based browsers the user must turn on "
                + "View > Developer > Allow JavaScript from Apple Events. Use a screenshot for now."
        }
        return (info.output.trimmed + "\n\n" + body.output.trimmed).clipped(K.Agent.maxToolOutput)
    }

    private static func script(_ source: String) async -> Shell.Result {
        await Shell.run("/usr/bin/osascript", ["-e", source], timeout: 15)
    }
}
