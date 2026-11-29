import SwiftUI

/// The always-visible route to the keyboard's permissions in Settings, with the path spelled out.
struct KeyboardSettingsButton: View {
    let status: SetupStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                status.openSettings()
            } label: {
                // Not a Label: inside a List, Label takes the row layout (icon column, title pinned left).
                HStack(spacing: 6) {
                    Image(systemName: "gearshape")
                    Text("Keyboard settings")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("home.keyboardSettings")
            Text("Settings › Armenian Phonetic › Keyboards › Allow Full Access")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
