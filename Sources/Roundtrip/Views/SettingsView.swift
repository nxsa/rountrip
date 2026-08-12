import SwiftUI

struct SettingsView: View {
    @AppStorage("samplingInterval") private var samplingInterval = 10.0
    @State private var launchAtLogin = LaunchAtLoginManager.isEnabled
    @State private var launchAtLoginError: String?

    var body: some View {
        Form {
            Section("General") {
                #if DEBUG
                Toggle("Launch Roundtrip at login", isOn: .constant(false))
                    .disabled(true)
                Text("Launch at login is disabled in debug builds.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                #else
                Toggle("Launch Roundtrip at login", isOn: launchAtLoginBinding)
                if let launchAtLoginError {
                    Text(launchAtLoginError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                #endif

                LabeledContent("Sampling interval") {
                    Picker("Sampling interval", selection: $samplingInterval) {
                        Text("5 seconds").tag(5.0)
                        Text("10 seconds").tag(10.0)
                        Text("15 seconds").tag(15.0)
                    }
                    .labelsHidden()
                }
            }

            Section("Data") {
                LabeledContent("Storage") {
                    Text("On this Mac")
                        .foregroundStyle(.secondary)
                }
                Text("Usage is measured on this Mac and may differ from your provider's meter.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Previous periods are stored locally until you clear them.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .padding()
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { newValue in
                do {
                    try LaunchAtLoginManager.setEnabled(newValue)
                    launchAtLogin = newValue
                    launchAtLoginError = nil
                } catch {
                    launchAtLoginError = error.localizedDescription
                }
            }
        )
    }
}
