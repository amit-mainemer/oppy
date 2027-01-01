import SwiftUI

/// One-click setup for models that cost nothing.
struct FreeModels: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject private var local = LocalModel.shared

    var body: some View {
        Section {
            row(K.Free.local, "Private and unlimited. Needs about \(local.choice.size) of disk space.") { localButton }
            if let error = local.error { Text(error).foregroundStyle(.red).font(.caption) }
            if !local.fitsThisMac {
                Text("This Mac has little memory, so a local model may be slow.").foregroundStyle(.orange).font(.caption)
            }
            row(K.Free.openRouter, "About 50 AI calls a day. Free key.") { useButton(K.Free.openRouter) }
            row(K.Free.gemini, "Daily limit varies. Free key. Google may use what you send to improve its products.") {
                useButton(K.Free.gemini)
            }
        } header: {
            Text("Use a free model")
        } footer: {
            Text("One request usually takes several AI calls. Free models can be slower and make more mistakes.")
        }
        .task {
            while !Task.isCancelled {
                await local.refresh()
                try? await Task.sleep(nanoseconds: K.Local.recheck)
            }
        }
    }

    @ViewBuilder private var localButton: some View {
        switch local.state {
        case .checking: ProgressView().controlSize(.small)
        case .noOllama: Link("Get Ollama", destination: URL(string: K.Local.downloadPage)!)
        case .stopped: Button("Open Ollama") { local.openOllama() }
        case .missing: Button("Download") { local.download { settings.useFree(K.Free.local) } }
        case .downloading(let part):
            ProgressView(value: part).frame(width: 80)
            Text("\(Int(part * 100))%").monospacedDigit().foregroundStyle(.secondary)
            Button("Cancel") { local.cancel() }
        case .ready: useButton(K.Free.local)
        }
    }

    @ViewBuilder private func useButton(_ option: FreeModel) -> some View {
        if settings.isUsing(option) {
            Label("In use", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        } else {
            Button("Use") { settings.useFree(option) }
        }
    }

    private func row<V: View>(_ option: FreeModel, _ note: String, @ViewBuilder _ action: () -> V) -> some View {
        LabeledContent {
            HStack(spacing: 8) { action() }
        } label: {
            Text(option.title)
            Text(note)
        }
    }
}
