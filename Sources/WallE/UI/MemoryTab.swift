import SwiftUI

struct MemoryTab: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var store = MemoryStore.shared
    @State private var draft = ""
    @State private var error: String?
    @State private var confirmClear = false

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $settings.memoryEnabled) {
                    Text("Remember conversations")
                    Text("Stored on this Mac. Relevant parts are sent to your model with each request.")
                }
            }
            Section("About you") {
                ForEach(store.facts) { fact in
                    HStack {
                        Text(fact.text)
                        Spacer()
                        Button { _ = store.forget(fact.id) } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .help("Forget this")
                    }
                }
                HStack {
                    TextField("Add a fact", text: $draft, prompt: Text("Add something to remember"))
                        .labelsHidden()
                        .onSubmit(add)
                    Button("Add", action: add).disabled(draft.trimmed.isEmpty)
                }
                if let error { Text(error).font(.caption).foregroundStyle(.red) }
            }
            Section {
                if store.today.isEmpty {
                    Text("Nothing yet.").foregroundStyle(.secondary)
                } else {
                    if !store.today.summary.isEmpty { Text(store.today.summary).font(.callout) }
                    ForEach(store.today.turns.suffix(8), id: \.at) { t in
                        LabeledContent(t.user, value: t.reply).lineLimit(2).font(.callout)
                    }
                    Button("Clear today") { store.clearToday() }
                }
            } header: {
                Text("Today")
            } footer: {
                Text("Long days are summarized. Days are deleted after \(K.Memory.keepDays) days.")
            }
            Button("Forget everything…", role: .destructive) { confirmClear = true }
                .confirmationDialog("Forget everything?", isPresented: $confirmClear) {
                    Button("Forget everything", role: .destructive) { store.clearAll() }
                } message: {
                    Text("Deletes all facts and conversations. This can't be undone.")
                }
        }
        .formStyle(.grouped)
    }

    private func add() {
        do {
            try store.remember(draft)
            draft = ""
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}
