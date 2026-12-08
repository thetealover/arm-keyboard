import Foundation

/// The learned words as the keyboard sees them during one session.
///
/// Loaded from the store on first use, so a new session never writes a near-empty store over saved words. Saved
/// after every `saveEvery` finished words and on `flush()`, never per keystroke. Without a working store (no App
/// Group, or Full Access off, where iOS accepts writes but keeps nothing) the session keeps its own copy.
public struct LearnedWordsSession {
    public static let saveEvery = 10

    private let settings: SharedSettings
    private var words = LearnedWords()
    private var storeWorks: Bool
    private var loaded = false
    private var unsaved = 0

    public init(settings: SharedSettings) {
        self.settings = settings
        self.storeWorks = settings.isAvailable
    }

    public var current: LearnedWords {
        mutating get {
            loadIfNeeded()
            return words
        }
    }

    /// No-op while "Word suggestions" or "Remember my words" is off.
    public mutating func recordUse(of word: String, isKnown: Bool, startsCapitalised: Bool?) {
        guard settings.learnsWords else { return }
        loadIfNeeded()
        words.recordUse(of: word, isKnown: isKnown, startsCapitalised: startsCapitalised)
        unsaved += 1
        if unsaved >= Self.saveEvery { flush() }
    }

    /// Saves now if anything changed since the last save.
    public mutating func flush() {
        guard unsaved > 0 else { return }
        unsaved = 0
        guard storeWorks else { return }
        if !settings.storeLearnedWords(words) { storeWorks = false }
    }

    private mutating func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        guard settings.learnsWords else { return }
        if storeWorks { words = settings.learnedWords }
    }
}
