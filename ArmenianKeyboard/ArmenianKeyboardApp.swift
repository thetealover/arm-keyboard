import SwiftUI

@main
struct ArmenianKeyboardApp: App {
    @State private var settings = AppSettings()

    var body: some Scene {
        WindowGroup {
            RootView().environment(settings).tint(.apricot)
        }
    }
}

/// The walkthrough until it has been completed once, then Home.
private struct RootView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        if settings.onboardingCompleted {
            HomeView()
        } else {
            OnboardingView {}
        }
    }
}
