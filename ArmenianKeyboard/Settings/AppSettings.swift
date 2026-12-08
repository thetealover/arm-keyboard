import KeyboardCore
import Observation

/// The app's one view of the settings it shares with the keyboard. Created once in `ArmenianKeyboardApp`
/// and injected through the SwiftUI environment; every change is written straight to the App Group.
@Observable @MainActor
final class AppSettings {
    @ObservationIgnored private let store: SharedSettings
    let status: SetupStatus

    var hapticsEnabled: Bool { didSet { store.hapticsEnabled = hapticsEnabled } }
    var soundEnabled: Bool { didSet { store.soundEnabled = soundEnabled } }
    var rememberEmoji: Bool { didSet { store.rememberEmoji = rememberEmoji } }
    var onboardingCompleted: Bool { didSet { store.onboardingCompleted = onboardingCompleted } }
    var letterLayout: LetterLayout { didSet { store.letterLayout = letterLayout } }
    var autoCapitalization: Bool { didSet { store.autoCapitalization = autoCapitalization } }
    var wordSuggestions: Bool { didSet { store.wordSuggestions = wordSuggestions } }
    /// Turning it off deletes the learned words (in `SharedSettings`).
    var rememberWords: Bool { didSet { store.rememberWords = rememberWords } }

    init(store: SharedSettings = SharedSettings()) {
        self.store = store
        status = SetupStatus(settings: store)
        hapticsEnabled = store.hapticsEnabled
        soundEnabled = store.soundEnabled
        rememberEmoji = store.rememberEmoji
        onboardingCompleted = store.onboardingCompleted
        letterLayout = store.letterLayout
        autoCapitalization = store.autoCapitalization
        wordSuggestions = store.wordSuggestions
        rememberWords = store.rememberWords
    }

    func clearRecentEmoji() { store.clearEmojiMemory() }
    func clearLearnedWords() { store.clearLearnedWords() }
}
