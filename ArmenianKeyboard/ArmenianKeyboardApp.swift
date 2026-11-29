import SwiftUI
import KeyboardCore

@main
struct ArmenianKeyboardApp: App {
    @State private var onboarded = SharedSettings().onboardingCompleted

    var body: some Scene {
        WindowGroup {
            if onboarded {
                HomeView()
            } else {
                OnboardingView { onboarded = true }
            }
        }
    }
}
