import SwiftUI

/// First-launch walkthrough (also opened from Home as "Show setup guide"): what the keyboard is, adding it,
/// Full Access (optional), and trying it. Swipe or use the buttons; Done finishes onboarding.
struct OnboardingView: View {
    var onFinish: () -> Void

    @Environment(AppSettings.self) private var settings
    private var status: SetupStatus { settings.status }
    @State private var step = 0
    @State private var tryText = ""
    @FocusState private var fieldFocused: Bool
    /// VoiceOver moves to the new step's title after Continue, Back, Skip or a swipe.
    @AccessibilityFocusState private var focusedTitle: Int?
    @Environment(\.scenePhase) private var scenePhase

    private static let lastStep = 3

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $step) {
                welcome.tag(0)
                addKeyboard.tag(1)
                fullAccess.tag(2)
                tryIt.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut, value: step)
            bottomBar
        }
        .background(
            LinearGradient(
                colors: [Color.apricot.opacity(0.10), Color(.systemBackground)],
                startPoint: .top, endPoint: .center
            )
            .ignoresSafeArea()
        )
        .onChange(of: scenePhase) { if scenePhase == .active { status.refresh() } }
        .onChange(of: step) {
            fieldFocused = step == Self.lastStep
            focusedTitle = step
        }
        .animation(.easeInOut(duration: 0.25), value: fieldFocused)
    }

    // MARK: Steps

    private var welcome: some View {
        OnboardingPage {
            TypingDemo().padding(.horizontal, -4)
        } title: {
            Text("Armenian Phonetic").accessibilityIdentifier("walkthrough.welcome")
                .accessibilityFocused($focusedTitle, equals: 0)
        } subtitle: {
            Text("Armenian letters where they sound like their Latin twins.")
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                FeatureRow(
                    symbol: "character.cursor.ibeam", title: "Type by sound",
                    detail: "Ք on Q, Ո on O, Ե on E — no new layout to learn.")
                FeatureRow(
                    symbol: "hand.tap", title: "Hold for more",
                    detail: "Digits on the top row, ? and ! close at hand.")
                FeatureRow(
                    symbol: "iphone.radiowaves.left.and.right", title: "Feels right",
                    detail: "Roomy keys, haptics and an emoji page.")
            }
        }
    }

    private var addKeyboard: some View {
        OnboardingPage {
            Hero(symbol: "keyboard.badge.ellipsis")
        } title: {
            Text("Add the keyboard").accessibilityIdentifier("walkthrough.add")
                .accessibilityFocused($focusedTitle, equals: 1)
        } subtitle: {
            Text("Three taps in Settings.")
        } content: {
            VStack(spacing: 12) {
                StepCard(number: 1, text: "Open Settings")
                StepCard(number: 2, text: "Tap Keyboards")
                StepCard(number: 3, text: "Turn on Armenian Phonetic")
                StatusPill(
                    isDone: status.keyboardEnabled, doneText: "Keyboard added",
                    todoText: "Ticks once you use the keyboard"
                )
                .padding(.top, 6)
            }
        }
    }

    private var fullAccess: some View {
        OnboardingPage {
            Hero(symbol: "lock.shield")
        } title: {
            Text("Allow Full Access").accessibilityIdentifier("walkthrough.access")
                .accessibilityFocused($focusedTitle, equals: 2)
        } subtitle: {
            Text("Optional — only for vibration.")
        } content: {
            VStack(alignment: .leading, spacing: 18) {
                FeatureRow(
                    symbol: "iphone.radiowaves.left.and.right", title: "Haptics",
                    detail: "iOS lets keyboards vibrate only with Full Access.")
                FeatureRow(
                    symbol: "wifi.slash", title: "Nothing leaves your phone",
                    detail: "The keyboard never connects to the internet or stores what you type.")
                FeatureRow(
                    symbol: "exclamationmark.triangle", title: "About the warning",
                    detail: "iOS shows the same warning for every keyboard.")
            }
        }
    }

    private var tryIt: some View {
        OnboardingPage {
            // While typing, the keyboard takes half the screen: drop the hero so the field and ticks stay visible.
            if !fieldFocused { Hero(symbol: "text.cursor").transition(.opacity.combined(with: .scale)) }
        } title: {
            Text("Try it").accessibilityIdentifier("walkthrough.try")
                .accessibilityFocused($focusedTitle, equals: 3)
        } subtitle: {
            Text("Hold the globe key and choose Armenian Phonetic.")
        } content: {
            VStack(spacing: 8) {
                TextField("Type here", text: $tryText, axis: .vertical)
                    .lineLimit(2...5)
                    .padding(14)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                    .focused($fieldFocused)
                    .accessibilityIdentifier("walkthrough.field")
                    .onChange(of: tryText) { status.refresh() }
                StatusPill(
                    isDone: status.keyboardEnabled, doneText: "Keyboard added",
                    todoText: "Ticks once you use the keyboard")
                StatusPill(
                    isDone: status.fullAccessSeen, doneText: "Full Access on when last used",
                    todoText: "Full Access not seen (optional)")
            }
        }
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(0...Self.lastStep, id: \.self) { index in
                    Capsule()
                        .fill(index == step ? Color.apricot : Color(.tertiaryLabel))
                        .frame(width: index == step ? 22 : 8, height: 8)
                }
            }
            .animation(.spring(duration: 0.3), value: step)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Step \(step + 1) of \(Self.lastStep + 1)"))
            .accessibilityIdentifier("walkthrough.progress")

            if step == Self.lastStep {
                primaryButton("Done", id: "walkthrough.done") {
                    settings.onboardingCompleted = true
                    onFinish()
                }
            } else {
                primaryButton("Continue", id: "walkthrough.continue") { step += 1 }
            }

            // One row when it fits; stacked at large text sizes.
            ViewThatFits(in: .horizontal) {
                HStack {
                    backLink
                    Spacer()
                    settingsLink
                    skipLink.padding(.leading, 12)
                }
                // VoiceOver reads these in the one-row order (Back, Open Settings, Skip).
                VStack(spacing: 10) {
                    settingsLink.accessibilitySortPriority(2)
                    skipLink.accessibilitySortPriority(1)
                    backLink.accessibilitySortPriority(3)
                }
                .accessibilityElement(children: .contain)
            }
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.5)  // shrink rather than cut "Open Settings" short at accessibility sizes
            .frame(minHeight: 22)
        }
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 12)
        // Solid, with a short fade above: scrolled content slides under it cleanly and the fade hints at more.
        .background(alignment: .top) {
            LinearGradient(
                colors: [Color(.systemBackground).opacity(0), Color(.systemBackground)],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: 28)
            .offset(y: -28)
            .allowsHitTesting(false)
        }
        .background(Color(.systemBackground))
    }

    @ViewBuilder private var backLink: some View {
        if step > 0 {
            Button("Back") { step -= 1 }.accessibilityIdentifier("walkthrough.back")
        }
    }

    @ViewBuilder private var settingsLink: some View {
        if step == 1 || step == 2 {
            Button("Open Settings") { status.openSettings() }
        }
    }

    @ViewBuilder private var skipLink: some View {
        if step == 2 {
            Button("Skip") { step += 1 }.accessibilityIdentifier("walkthrough.skip")
        }
    }

    private func primaryButton(_ title: LocalizedStringKey, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.5)  // one word: shrink rather than split it at accessibility sizes
                .frame(maxWidth: .infinity, minHeight: 54)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 16))
        .accessibilityIdentifier(id)
    }
}
