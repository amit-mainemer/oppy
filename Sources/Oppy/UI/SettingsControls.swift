import SwiftUI

struct PresetPicker: View {
    let presets: [ServicePreset]
    let selection: String
    let select: (String) -> Void

    private var keyPage: URL? { presets.first { $0.name == selection }?.keyPage.flatMap(URL.init) }

    var body: some View {
        Picker("Service", selection: Binding(get: { selection }, set: select)) {
            ForEach(presets) { Text($0.name).tag($0.name) }
            Text(K.Presets.custom).tag(K.Presets.custom)
        }
        if let keyPage { Link("Get an API key from \(selection)", destination: keyPage).font(.caption) }
    }
}

struct KeyField: View {
    let url: String
    @Binding var key: String

    var body: some View {
        SecureField("API key", text: $key, prompt: Text(url.isLocalURL ? "Usually not needed" : "Paste your key"))
    }
}

struct TestRow: View {
    let label: String
    let run: () async throws -> String
    @State private var result: (ok: Bool, text: String)?
    @State private var testing = false

    var body: some View {
        HStack {
            Button(testing ? "Testing…" : label) { test() }.disabled(testing)
            if let r = result {
                Label(r.text, systemImage: r.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.caption).foregroundStyle(r.ok ? .green : .red).lineLimit(3)
            }
        }
    }

    private func test() {
        testing = true
        result = nil
        Task {
            do { result = (true, try await run()) } catch { result = (false, error.localizedDescription) }
            testing = false
        }
    }
}
