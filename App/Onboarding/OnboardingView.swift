import SwiftUI
import KeyboardCore

/// Placeholder until the walkthrough is built: one "Done" that finishes onboarding.
struct OnboardingView: View {
    var onFinish: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Text("Armenian Phonetic").font(.largeTitle.bold())
            Button("Done") {
                SharedSettings().onboardingCompleted = true
                onFinish()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}
