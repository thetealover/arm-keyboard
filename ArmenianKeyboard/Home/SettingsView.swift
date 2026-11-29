import SwiftUI
import KeyboardCore

struct SettingsView: View {
    let status: SetupStatus
    @State private var haptics = SharedSettings().hapticsEnabled
    @State private var sound = SharedSettings().soundEnabled
    @State private var rememberEmoji = SharedSettings().rememberEmoji
    @State private var confirmingClear = false

    var body: some View {
        Form {
            Section {
                Toggle("Vibration", isOn: $haptics)
                    .onChange(of: haptics) { SharedSettings().hapticsEnabled = haptics }
            } footer: {
                Text("Needs Allow Full Access")
            }
            Section {
                Toggle("Key sound", isOn: $sound)
                    .onChange(of: sound) { SharedSettings().soundEnabled = sound }
            } footer: {
                Text("Follows the system Keyboard Clicks setting")
            }
            Section {
                Toggle("Remember recent emoji", isOn: $rememberEmoji)
                    .onChange(of: rememberEmoji) { SharedSettings().rememberEmoji = rememberEmoji }
                Button("Clear recent emoji", role: .destructive) { confirmingClear = true }
                    .disabled(!rememberEmoji)
            } footer: {
                Text("Kept only on this phone.")
            }
            .alert("Clear recent emoji?", isPresented: $confirmingClear) {
                Button("Clear", role: .destructive) { SharedSettings().clearEmojiMemory() }
                Button("Cancel", role: .cancel) {}
            }
            Section {
                KeyboardSettingsButton(status: status)
            }
            Section("Privacy") {
                Label("This keyboard never connects to the internet and never stores what you type, except your recent emoji, kept only on this phone.",
                      systemImage: "lock.shield")
                    .font(.callout)
            }
        }
        .navigationTitle("Settings")
    }
}
