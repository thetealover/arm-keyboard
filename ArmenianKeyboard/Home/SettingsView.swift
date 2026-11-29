import KeyboardCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @State private var confirmingClear = false

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Toggle("Vibration", isOn: $settings.hapticsEnabled)
            } footer: {
                Text("Needs Allow Full Access")
            }
            Section {
                Toggle("Key sound", isOn: $settings.soundEnabled)
            } footer: {
                Text("Follows the system Keyboard Clicks setting")
            }
            Section {
                Toggle("Remember recent emoji", isOn: $settings.rememberEmoji)
                Button("Clear recent emoji", role: .destructive) { confirmingClear = true }
                    .disabled(!settings.rememberEmoji)
            } footer: {
                Text("Kept only on this phone.")
            }
            .alert("Clear recent emoji?", isPresented: $confirmingClear) {
                Button("Clear", role: .destructive) { settings.clearRecentEmoji() }
                Button("Cancel", role: .cancel) {}
            }
            Section {
                KeyboardSettingsButton(status: settings.status)
            }
            Section("Privacy") {
                Label(
                    "This keyboard never connects to the internet and never stores what you type, except your recent emoji, kept only on this phone.",
                    systemImage: "lock.shield"
                )
                .font(.callout)
            }
        }
        .navigationTitle("Settings")
    }
}
