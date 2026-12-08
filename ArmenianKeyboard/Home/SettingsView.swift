import KeyboardCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @State private var confirmingClear = false
    @State private var confirmingForget = false

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section("Layout") {
                ForEach(LetterLayout.allCases, id: \.self) { layout in
                    LayoutChoice(layout: layout, isSelected: settings.letterLayout == layout) {
                        settings.letterLayout = layout
                    }
                }
            }
            Section {
                Toggle("Auto-capitalization", isOn: $settings.autoCapitalization)
                    .accessibilityIdentifier("settings.autoCapitalization")
            } footer: {
                Text("A capital letter at the start of a sentence: after ։ : . ? ! and a new line.")
            }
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
                Toggle("Word suggestions", isOn: $settings.wordSuggestions)
                    .accessibilityIdentifier("settings.wordSuggestions")
                Toggle("Remember my words", isOn: $settings.rememberWords)
                    .disabled(!settings.wordSuggestions)
                Button("Forget learned words", role: .destructive) { confirmingForget = true }
                    .disabled(!settings.wordSuggestions || !settings.rememberWords)
            } footer: {
                Text("Learned words are kept only on this phone.")
            }
            .alert("Forget learned words?", isPresented: $confirmingForget) {
                Button("Forget", role: .destructive) { settings.clearLearnedWords() }
                Button("Cancel", role: .cancel) {}
            }
            Section {
                KeyboardSettingsButton(status: settings.status)
            }
            Section("Privacy") {
                Label(
                    "This keyboard never connects to the internet and never stores what you type, except your recent emoji and the words it has learned, kept only on this phone.",
                    systemImage: "lock.shield"
                )
                .font(.callout)
                Text(
                    "The word list is built from Armenian Wikipedia and OpenSubtitles (FrequencyWords), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)."
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
    }
}

/// One letters layout to pick: its name over a picture of its letters page, checked when it is the chosen one.
private struct LayoutChoice: View {
    let layout: LetterLayout
    let isSelected: Bool
    let choose: () -> Void

    private var name: LocalizedStringKey {
        switch layout {
        case .tenColumns: "10 columns"
        case .elevenColumns: "11 columns"
        }
    }

    var body: some View {
        Button(action: choose) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(name).lineLimit(1).minimumScaleFactor(0.5)
                    Spacer()
                    if isSelected { Image(systemName: "checkmark").foregroundStyle(.tint) }
                }
                LayoutPreview(layout: layout)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())  // the whole row is the button
        }
        .buttonStyle(.plain)  // keeps the names and the preview's icons out of the tint
        .accessibilityIdentifier("settings.layout.\(layout.rawValue)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
