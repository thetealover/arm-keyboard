import SwiftUI
import Observation
import KeyboardCore

/// What the app knows about the keyboard's setup. It shows only what the keyboard has itself recorded,
/// never a guess: "added" once the keyboard has appeared, Full Access as "on when last used".
@Observable
final class SetupStatus {
    private let settings: SharedSettings
    private(set) var keyboardEnabled = false
    private(set) var fullAccessSeen = false

    init(settings: SharedSettings = SharedSettings()) {
        self.settings = settings
        refresh()
    }

    /// Call on `scenePhase == .active` and as the try-it text changes.
    func refresh() {
        keyboardEnabled = settings.keyboardLastSeen != nil
        fullAccessSeen = settings.fullAccessLastSeen != nil
    }

    /// Opens this app's page in Settings, where Keyboards › Allow Full Access lives.
    @MainActor
    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
