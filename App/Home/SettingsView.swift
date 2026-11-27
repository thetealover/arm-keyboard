import SwiftUI
import KeyboardCore

struct SettingsView: View {
    let status: SetupStatus
    @State private var haptics = SharedSettings().hapticsEnabled
    @State private var sound = SharedSettings().soundEnabled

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
                KeyboardSettingsButton(status: status)
            }
            Section("Privacy") {
                Label("This keyboard never connects to the internet and never stores what you type.",
                      systemImage: "lock.shield")
                    .font(.callout)
            }
        }
        .navigationTitle("Settings")
    }
}
