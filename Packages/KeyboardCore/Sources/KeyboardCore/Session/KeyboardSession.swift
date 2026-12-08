import Foundation

/// The keyboard's behaviour against one host text field: typing, auto-capitalisation, pages, word suggestions
/// and learning, and the emoji page's memory. Views report key actions here; the controller only draws and performs `SystemRequest`s.
///
/// A class, not a struct: edits reach the host through `TextProxy`, and a host may report the text change
/// back synchronously. Re-entering a struct stored in the controller during its own mutating call would trap
/// (Swift exclusivity); calls on a class reference do not.
@MainActor
public final class KeyboardSession {
    private let proxy: TextProxy
    private var engine = TypingEngine()
    private var emoji: EmojiSession
    /// The app's Auto-capitalisation toggle; when off, the field is treated as asking for no capitals.
    private var autoCapitalization: Bool
    private var cursorDrag = CursorDrag(before: nil, after: nil)

    // Suggestions
    private var wordList = WordList.empty
    private var learned: LearnedWordsSession
    /// The app's "Word suggestions" switch.
    private var suggestionsOn: Bool
    /// The word the keyboard has just typed, not yet finished. If the host then empties the field (a chat app's
    /// Send button), it is learned as finished.
    private var pending: (word: TypedWord, startsCapitalised: Bool?)?
    /// The text before the cursor right after a tap on a suggestion; while it still stands, punctuation takes the
    /// tap's space.
    private var textAfterPick: String?
    /// True while this session edits the field, so a host reporting those edits back is not taken for the user
    /// or the app changing the field.
    private var isEditing = false

    static let spaceTakers: Set<String> = ["։", "՝", ",", ".", ":", ";", "?", "!"]

    public init(proxy: TextProxy, settings: SharedSettings) {
        self.proxy = proxy
        self.emoji = EmojiSession(settings: settings)
        self.autoCapitalization = settings.autoCapitalization
        self.learned = LearnedWordsSession(settings: settings)
        self.suggestionsOn = settings.wordSuggestions
    }

    /// Words for the bar, best first, at most three, in the case of the typed word.
    public private(set) var suggestions: [String] = []

    public var state: KeyboardState { engine.state }

    /// Armenian label for the field's return key; nil means draw the return symbol.
    public var returnLabel: String? { ReturnKeyLabel.text(for: proxy.returnKind) }

    public func label(for key: Key) -> String? { engine.label(for: key) }

    /// Applies the action to the field, then re-reads the context. Returns what only the controller can do.
    public func perform(_ action: KeyAction, at time: TimeInterval) -> [SystemRequest] {
        isEditing = true
        defer { isEditing = false }
        let typedByKeyboard = pending?.word.letters
        // A finished word or a backspace ends the pending word; shift, pages and marks like ՜ leave it waiting.
        if action == .backspace || Self.endsWord(action) { pending = nil }
        if case .symbol(let mark) = action, Self.spaceTakers.contains(mark), let after = textAfterPick,
            proxy.textBeforeCursor == after
        {
            proxy.deleteBackward()
        }
        if action != .shift, !Self.isPageSwitch(action) { textAfterPick = nil }  // the 123 page's . still takes it
        // Only a word this keyboard typed is learned: not pasted, dictated or earlier text, nor a tapped
        // suggestion again (learned when tapped).
        if Self.endsWord(action), let word = currentWord(), word.letters == typedByKeyboard {
            learn(word, startsCapitalised: startsCapitalised(word))
        }

        var requests: [SystemRequest] = []
        for effect in engine.handle(action, at: time) {
            switch effect {
            case .insert(let text): proxy.insert(text)
            case .deleteBackward: proxy.deleteBackward()
            case .advanceToNextKeyboard: requests.append(.advanceToNextKeyboard)
            case .dismissKeyboard: requests.append(.dismissKeyboard)
            }
        }
        if case .letter = action, let word = currentWord() { pending = (word, startsCapitalised(word)) }
        refresh()
        return requests
    }

    /// Takes a copy of the text around the cursor for this drag on space (see `CursorDrag`).
    public func beginCursorDrag() {
        cursorDrag = CursorDrag(before: proxy.textBeforeCursor, after: proxy.textAfterCursor)
    }

    /// One step sideways (±1) during a drag.
    public func moveCursor(by offset: Int) { proxy.moveCursor(by: cursorDrag.move(horizontally: offset)) }

    /// One line up (-1) or down (+1) during a drag; nothing happens when there is no such line.
    public func moveCursor(lines: Int) {
        let offset = cursorDrag.move(lines: lines)
        if offset != 0 { proxy.moveCursor(by: offset) }
    }

    /// Call when the host reports a text or selection change. Finishes the pending word if the field was emptied
    /// (a chat app's Send button), drops it if the field moved on, then re-reads the context.
    public func textDidChange() {
        if !isEditing, let waiting = pending {
            if (proxy.textBeforeCursor ?? "").isEmpty, (proxy.textAfterCursor ?? "").isEmpty {
                pending = nil
                learn(waiting.word, startsCapitalised: waiting.startsCapitalised)
            } else if currentWord()?.letters != waiting.word.letters {
                pending = nil
            }
        }
        refresh()
    }

    /// Re-reads the context into the engine and recomputes the suggestions.
    private func refresh() {
        let mode = autoCapitalization ? proxy.capitalization : .none
        engine.contextDidChange(
            TextContext(before: proxy.textBeforeCursor, mode: mode, hasSelection: proxy.hasSelection))
        suggestions = computeSuggestions()
    }

    /// New shared settings (re-read each time the keyboard appears); page and shift state are kept.
    public func settingsDidChange(_ settings: SharedSettings) {
        emoji = EmojiSession(settings: settings)
        autoCapitalization = settings.autoCapitalization
        suggestionsOn = settings.wordSuggestions
        learned.flush()
        learned = LearnedWordsSession(settings: settings)
        _ = learned.current  // load now, while the keyboard appears, not on the first keystroke
    }

    // MARK: Suggestions

    /// The built-in words; the keyboard loads them off the main thread and hands them over when ready.
    public func setWordList(_ list: WordList) {
        wordList = list
        suggestions = computeSuggestions()
    }

    /// Replaces the typed part of the word with `word` and a space, and counts it as a use.
    public func pickSuggestion(_ word: String) {
        guard !proxy.hasSelection, let typed = currentWord() else { return }
        isEditing = true
        pending = nil
        let informative = startsCapitalised(typed) != nil
        for _ in 0..<typed.text.count { proxy.deleteBackward() }
        proxy.insert(word + " ")
        isEditing = false
        let letters = word.filter(ArmenianWord.isLetter)
        learn(
            TypedWord(text: word, letters: letters),
            startsCapitalised: informative ? letters.first?.isUppercase : nil)
        textAfterPick = proxy.textBeforeCursor
        refresh()
    }

    /// Saves learned words, and forgets the pending word and the tap's space.
    public func keyboardWillDisappear() {
        learned.flush()
        pending = nil
        textAfterPick = nil
    }

    private func currentWord() -> TypedWord? {
        ArmenianWord.current(before: proxy.textBeforeCursor, after: proxy.textAfterCursor)
    }

    private func computeSuggestions() -> [String] {
        guard suggestionsOn, !engine.state.showsEmoji, !proxy.autocorrectionDisabled, !proxy.hasSelection,
            let typed = currentWord()
        else { return [] }
        let prefix = ArmenianWord.folded(typed.letters)
        var words = learned.current.completions(ofFolded: prefix, limit: 3)
        var shown = Set(words.map(ArmenianWord.folded))
        for word in wordList.completions(ofFolded: prefix, limit: 3 + words.count) where words.count < 3 {
            if shown.insert(ArmenianWord.folded(word)).inserted { words.append(word) }
        }
        let capsLock = engine.state.shift == .locked
        return words.map { ArmenianWord.matchCase($0, typed: typed.letters, capsLock: capsLock) }
    }

    /// Keys that end the word before the cursor: space, return, punctuation, digits, emoji. Not the marks that
    /// sit inside words.
    private static func endsWord(_ action: KeyAction) -> Bool {
        switch action {
        case .space, .returnKey: true
        case .symbol(let s): !(s.count == 1 && s.first.map(ArmenianWord.isIgnoredMark) == true)
        default: false
        }
    }

    /// nil when the capital says nothing about names: at a sentence start (whatever the app's auto-capitalisation
    /// switch says) or in all capitals. Otherwise whether the word starts with a capital. `word` must end at the
    /// cursor.
    private func startsCapitalised(_ word: TypedWord) -> Bool? {
        if word.letters.count >= 2, word.letters.allSatisfy(\.isUppercase) { return nil }
        let before = String((proxy.textBeforeCursor ?? "").dropLast(word.text.count))
        let mode: CapitalizationMode = proxy.capitalization == .none ? .sentences : proxy.capitalization
        if AutoCapitalization.shouldCapitalize(TextContext(before: before, mode: mode)) { return nil }
        return word.letters.first?.isUppercase
    }

    private static func isPageSwitch(_ action: KeyAction) -> Bool {
        if case .switchPage = action { true } else { false }
    }

    private func learn(_ word: TypedWord, startsCapitalised: Bool?) {
        guard word.letters.count >= 2, !proxy.autocorrectionDisabled, !proxy.spellCheckingDisabled else { return }
        learned.recordUse(
            of: word.letters, isKnown: wordList.contains(folded: ArmenianWord.folded(word.letters)),
            startsCapitalised: startsCapitalised)
    }

    // MARK: Emoji page

    public func openEmojiPage() -> EmojiMemory { emoji.open() }

    /// Types the emoji and remembers it. Symbols never touch shift, so the time does not matter here.
    public func pickEmoji(_ text: String, base: String) -> EmojiMemory {
        _ = perform(.symbol(text), at: 0)
        emoji.recordUse(of: base)
        return emoji.current
    }

    public func chooseTone(_ tone: SkinTone, for base: String) -> EmojiMemory {
        emoji.setTone(tone, for: base)
        return emoji.current
    }
}
