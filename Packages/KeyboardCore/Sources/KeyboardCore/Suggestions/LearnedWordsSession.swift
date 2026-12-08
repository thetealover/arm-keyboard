import Foundation

/// The learned words as the keyboard sees them during one session.
///
/// Loaded from the store on first use, so a new session never writes a near-empty store over saved words. Saved
/// after every `saveEvery` finished words and on `flush()`, never per keystroke, and in the background: a full
/// store takes milliseconds to write, too long for the key press that finishes a word. Without a working store (no
/// App Group, or Full Access off, where iOS accepts writes but keeps nothing) the session keeps its own copy.
public struct LearnedWordsSession {
    public static let saveEvery = 10

    /// Every read and write of the store in this process, in order: a keyboard that reappears reads only after its
    /// previous session's last save has landed.
    private static let storeQueue = DispatchQueue(label: "LearnedWordsSession.store", qos: .utility)

    /// Set from the store queue when a save reads back nothing; then the session stops saving.
    private final class Health: @unchecked Sendable {  // `broken` is guarded by `lock`
        private let lock = NSLock()
        private var broken = false
        var isBroken: Bool { lock.withLock { broken } }
        func markBroken() { lock.withLock { broken = true } }
    }

    private let settings: SharedSettings
    private var words = LearnedWords()
    private let health = Health()
    /// True once the store has really been read; a session that appeared with learning off reads it later, when
    /// learning is turned on, so it never saves a near-empty copy over the saved words.
    private var loaded = false
    /// `SharedSettings.learnedWordsGeneration` when this copy was loaded; a change means the app cleared the words.
    private var generation = 0
    private var unsaved = 0

    public init(settings: SharedSettings) {
        self.settings = settings
        if !settings.isAvailable { health.markBroken() }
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
        dropIfCleared()
        words.recordUse(of: word, isKnown: isKnown, startsCapitalised: startsCapitalised)
        unsaved += 1
        if unsaved >= Self.saveEvery { flush() }
    }

    /// Starts a save if anything changed since the last one. Returns at once; the write happens in the background.
    public mutating func flush() {
        guard unsaved > 0 else { return }
        unsaved = 0
        guard !health.isBroken else { return }
        dropIfCleared()
        let (snapshot, settings, health) = (words, settings, health)
        Self.storeQueue.async {
            if !settings.storeLearnedWords(snapshot) { health.markBroken() }
        }
    }

    /// Returns once every save started so far has landed (for tests).
    public func waitForSaves() async {
        await withCheckedContinuation { done in Self.storeQueue.async { done.resume() } }
    }

    private mutating func loadIfNeeded() {
        guard !loaded, settings.learnsWords else { return }
        loaded = true
        generation = settings.learnedWordsGeneration
        guard !health.isBroken else { return }
        let settings = settings
        guard let stored = Self.storeQueue.sync(execute: { settings.readLearnedWords() }) else {
            health.markBroken()  // unreadable: learn for this session, never save over it
            return
        }
        words = stored
    }

    /// The app cleared the words while this keyboard was open: forget this copy too.
    private mutating func dropIfCleared() {
        let current = settings.learnedWordsGeneration
        guard current != generation else { return }
        generation = current
        words = LearnedWords()
    }
}
