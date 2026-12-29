import SwiftUI

/// Settings: enter the API key (stored in Keychain) and read a short note about
/// the on-device alternative. Kept intentionally minimal.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey = ""
    @State private var saved = false
    @State private var saveFailed = false
    @AppStorage("relay.model") private var model = ""

    private let keyStore = KeychainStore(service: "ai.relay.apikey")

    var body: some View {
        NavigationStack {
            Form {
                Section("Cloud provider") {
                    TextField("Anthropic model ID", text: $model)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("sk-ant-…", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Save") {
                        saved = keyStore.save(apiKey.trimmingCharacters(in: .whitespacesAndNewlines))
                        saveFailed = !saved
                    }
                    if saveFailed { Text("Keychain update failed. Check your key.") }
                    if saved {
                        Label("Saved to Keychain", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.footnote)
                    }
                }

                Section("Data use") {
                    Text("The cloud model receives conversation text and tool outputs. Use a personal development key only.")
                    Button("Remove key", role: .destructive) {
                        saveFailed = !keyStore.clear()
                        if !saveFailed { apiKey = ""; saved = false }
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { apiKey = keyStore.read() ?? "" }
        }
    }
}
