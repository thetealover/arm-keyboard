import SwiftUI

/// The always-visible route to the keyboard's permissions in Settings, with the path spelled out.
struct KeyboardSettingsButton: View {
    let status: SetupStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                status.openSettings()
            } label: {
                Label("Keyboard settings", systemImage: "gearshape")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Text("Settings › Armenian Phonetic › Keyboards › Allow Full Access")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
