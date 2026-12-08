public enum CapitalizationMode: Sendable { case none, words, sentences, allCharacters }

public struct TextContext: Equatable, Sendable {
    public var before: String?  // text before the cursor; nil when the host gives none
    public var mode: CapitalizationMode
    /// Text is selected: backspace then deletes the selection and nothing more.
    public var hasSelection: Bool
    public init(before: String?, mode: CapitalizationMode, hasSelection: Bool = false) {
        self.before = before
        self.mode = mode
        self.hasSelection = hasSelection
    }
}

public enum AutoCapitalization {
    static let sentenceEnds: Set<Character> = ["։", ":", "?", "!", "."]

    public static func shouldCapitalize(_ context: TextContext) -> Bool {
        switch context.mode {
        case .none: return false
        case .allCharacters: return true
        case .words, .sentences: break
        }
        guard let before = context.before, !before.allSatisfy(\.isWhitespace) else { return true }
        guard let last = before.last else { return true }
        switch context.mode {
        case .words:
            return last.isWhitespace
        default:
            if last.isNewline { return true }
            // A sentence end followed by one or more spaces. Owner, 2026-12-08: `:` counts (often typed for ։),
            // and so do `?`, `!` and `.`.
            let trailing = before.reversed().prefix { $0 == " " }
            guard !trailing.isEmpty, let end = before.dropLast(trailing.count).last else { return false }
            return Self.sentenceEnds.contains(end)
        }
    }
}

extension TypingEngine {
    /// Call after every applied edit and whenever the host reports a text or selection change.
    /// Auto-capitalisation reacts to changes only: re-reporting the same text (as happens right after the
    /// user taps shift) leaves the user's choice alone.
    public mutating func contextDidChange(_ context: TextContext) {
        guard context != lastContext else { return }
        lastContext = context
        guard state.shift != .locked else { return }
        if AutoCapitalization.shouldCapitalize(context) {
            if state.shift == .off { setAutomaticShift(true) }
        } else if state.shift == .on, isShiftAutomatic {
            setAutomaticShift(false)
        }
    }
}
