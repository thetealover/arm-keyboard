import KeyboardCore
import SwiftUI

/// First-launch walkthrough: what it is, add the keyboard, Full Access (optional), try it.
struct OnboardingView: View {
    var onFinish: () -> Void

    @State private var step = 0
    @Environment(AppSettings.self) private var settings
    private var status: SetupStatus { settings.status }
    @State private var tryText = ""
    @FocusState private var fieldFocused: Bool
    @Environment(\.scenePhase) private var scenePhase

    private let lastStep = 3

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch step {
                    case 0: welcome
                    case 1: addKeyboard
                    case 2: fullAccess
                    default: tryIt
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            controls
        }
        .onChange(of: scenePhase) { if scenePhase == .active { status.refresh() } }
        .onChange(of: step) { fieldFocused = step == lastStep }
    }

    // MARK: Steps

    private var welcome: some View {
        Group {
            Text("Armenian Phonetic").font(.largeTitle.bold())
            Text("Armenian letters on the keys of the Latin letters they sound like, with haptic feedback.")
                .font(.title3)
                .foregroundStyle(.secondary)
            LayoutPreview()
        }
    }

    private var addKeyboard: some View {
        Group {
            Text("Add the keyboard").font(.title.bold())
            VStack(alignment: .leading, spacing: 8) {
                Text("1. Tap Open Settings.")
                Text("2. Tap Keyboards.")
                Text("3. Turn on Armenian Phonetic.")
            }
            .font(.body)
            openSettings
            check(
                status.keyboardEnabled, done: "Keyboard added",
                todo: "Not seen yet — it ticks once you use the keyboard")
        }
    }

    private var fullAccess: some View {
        Group {
            Text("Allow Full Access (optional)").font(.title.bold())
            Label(
                "Full Access is needed only for vibration on key presses.",
                systemImage: "iphone.radiowaves.left.and.right")
            Label(
                "Nothing you type leaves your phone. This keyboard never connects to the internet.",
                systemImage: "lock.shield")
            Label(
                "iOS shows a warning when you turn it on. The same warning appears for every keyboard.",
                systemImage: "exclamationmark.triangle")
            openSettings
        }
    }

    private var tryIt: some View {
        Group {
            Text("Try it").font(.title.bold())
            Text("Tap the field, then hold the globe key and choose Armenian Phonetic.")
            TextField("Type here", text: $tryText, axis: .vertical)
                .lineLimit(3...6)
                .textFieldStyle(.roundedBorder)
                .focused($fieldFocused)
                .onChange(of: tryText) { status.refresh() }
            check(
                status.keyboardEnabled, done: "Keyboard added",
                todo: "Not seen yet — it ticks once you use the keyboard")
            check(status.fullAccessSeen, done: "Full Access — on when last used", todo: "Full Access — not seen yet")
        }
    }

    // MARK: Pieces

    private var openSettings: some View {
        Button {
            status.openSettings()
        } label: {
            Label("Open Settings", systemImage: "gearshape").frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    private func check(_ done: Bool, done doneText: LocalizedStringKey, todo: LocalizedStringKey) -> some View {
        Label {
            Text(done ? doneText : todo)
        } icon: {
            Image(systemName: done ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(done ? .green : .secondary)
        }
    }

    private var controls: some View {
        HStack {
            if step > 0 {
                Button("Back") { step -= 1 }
            }
            Spacer()
            if step == 2 {
                Button("Skip") { step += 1 }
            }
            if step < lastStep {
                Button("Continue") { step += 1 }.buttonStyle(.borderedProminent)
            } else {
                Button("Done") {
                    settings.onboardingCompleted = true
                    onFinish()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .controlSize(.large)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
    }
}
