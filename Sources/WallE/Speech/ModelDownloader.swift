import Foundation

@MainActor
final class ModelDownloader: ObservableObject {
    @Published var downloading: String?
    @Published var error: String?

    func download(_ file: String) {
        guard downloading == nil, let url = URL(string: K.Whisper.modelBaseURL + file) else { return }
        downloading = file
        error = nil
        Task {
            defer { downloading = nil }
            do {
                let (tmp, resp) = try await URLSession.shared.download(from: url)
                guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw WallEError("Download failed.") }
                let dest = WhisperLocator.modelsDir.appendingPathComponent(file)
                try? FileManager.default.removeItem(at: dest)
                try FileManager.default.moveItem(at: tmp, to: dest)
                AppSettings.shared.whisperModelPath = dest.path
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
