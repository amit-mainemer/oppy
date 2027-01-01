import Foundation

/// Carries memory, models and usage over from the app's first name. Never overwrites newer files.
enum OldData {
    static func move(in base: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0],
                     defaults: UserDefaults = .standard) {
        let fm = FileManager.default
        let old = base.appendingPathComponent(K.oldName), new = base.appendingPathComponent(K.appName)
        guard fm.fileExists(atPath: old.path) else { return }
        try? fm.createDirectory(at: new, withIntermediateDirectories: true)
        for item in contents(old) {
            try? fm.moveItem(at: item, to: new.appendingPathComponent(item.lastPathComponent))
        }
        // Old logs are pruned in name order, so they need the new name too.
        for log in contents(new.appendingPathComponent("memory/transcripts")) where log.lastPathComponent.hasPrefix(K.oldName) {
            let name = K.appName + log.lastPathComponent.dropFirst(K.oldName.count)
            try? fm.moveItem(at: log, to: log.deletingLastPathComponent().appendingPathComponent(name))
        }
        if contents(old).isEmpty { try? fm.removeItem(at: old) }
        if let model = defaults.string(forKey: K.Keys.whisperModelPath), model.hasPrefix(old.path + "/") {
            let moved = new.path + model.dropFirst(old.path.count)
            if fm.fileExists(atPath: moved) { defaults.set(moved, forKey: K.Keys.whisperModelPath) }
        }
    }

    private static func contents(_ dir: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
    }
}
