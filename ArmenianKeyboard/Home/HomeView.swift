import SwiftUI

struct HomeView: View {
    @Environment(AppSettings.self) private var settings
    private var status: SetupStatus { settings.status }
    @State private var tryText = ""
    @FocusState private var tryFocused: Bool
    /// Where the Try it field is, in the list's coordinates: a tap anywhere else closes the keyboard.
    @State private var tryFieldFrame = CGRect.zero
    @State private var showsGuide = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 6) {
                        Image(systemName: "keyboard")
                            .font(.system(size: 34))
                            .foregroundStyle(.tint)
                        Text(verbatim: "ABoard")
                            .font(.title2.bold())
                            .accessibilityIdentifier("home.title")
                        Text("An Armenian keyboard for iPhone and iPad.")
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }

                Section("Setup") {
                    StatusRow(
                        done: status.keyboardEnabled,
                        doneText: "Keyboard added",
                        todoText: "Open the keyboard once in the field below")
                    StatusRow(
                        done: status.fullAccessSeen,
                        doneText: "Full Access — on when last used",
                        todoText: "Full Access — not seen yet")
                    KeyboardSettingsButton(status: status)
                }

                Section("Try it here") {
                    TextField("Type something", text: $tryText, axis: .vertical)
                        .lineLimit(3...6)
                        .accessibilityIdentifier("home.tryField")
                        .focused($tryFocused)
                        .onGeometryChange(for: CGRect.self) {
                            $0.frame(in: .named("home"))
                        } action: {
                            tryFieldFrame = $0
                        }
                        .onChange(of: tryText) { status.refresh() }
                }

                Section {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label("Settings", systemImage: "slider.horizontal.3")
                    }
                    .accessibilityIdentifier("home.settings")
                    Button {
                        showsGuide = true
                    } label: {
                        Label("Show setup guide", systemImage: "questionmark.circle")
                    }
                }
            }
            .coordinateSpace(.named("home"))
            // Owner: a tap outside Try it here closes the keyboard; dragging the list down does too, as in iOS.
            .scrollDismissesKeyboard(.interactively)
            // Only while typing: on a List the extra gesture would otherwise swallow row taps (Settings).
            .simultaneousGesture(
                SpatialTapGesture(coordinateSpace: .named("home")).onEnded { tap in
                    if !tryFieldFrame.contains(tap.location) { tryFocused = false }
                },
                including: tryFocused ? .all : .subviews
            )
            .navigationTitle(Text(verbatim: "ABoard"))
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showsGuide) {
                OnboardingView { showsGuide = false }
            }
            .onChange(of: scenePhase) { if scenePhase == .active { status.refresh() } }
        }
    }
}

private struct StatusRow: View {
    let done: Bool
    let doneText: LocalizedStringKey
    let todoText: LocalizedStringKey

    var body: some View {
        Label {
            Text(done ? doneText : todoText)
        } icon: {
            Image(systemName: done ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(done ? .green : .orange)
        }
    }
}
