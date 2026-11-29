import Foundation

/// The keyboard's behaviour against one host text field: typing, auto-capitalisation, pages and the emoji
/// page's memory. Views report key actions here; the controller only draws and performs `SystemRequest`s.
///
/// A class, not a struct: edits reach the host through `TextProxy`, and a host may report the text change
/// back synchronously. Re-entering a struct stored in the controller during its own mutating call would trap
/// (Swift exclusivity); calls on a class reference do not.
@MainActor
public final class KeyboardSession {
    private let proxy: TextProxy
    private var engine = TypingEngine()
    private var emoji: EmojiSession

    public init(proxy: TextProxy, settings: SharedSettings) {
        self.proxy = proxy
        self.emoji = EmojiSession(settings: settings)
    }

    public var state: KeyboardState { engine.state }

    /// Armenian label for the field's return key; nil means draw the return symbol.
    public var returnLabel: String? { ReturnKeyLabel.text(for: proxy.returnKind) }

    public func label(for key: Key) -> String? { engine.label(for: key) }

    /// Applies the action to the field, then re-reads the context. Returns what only the controller can do.
    public func perform(_ action: KeyAction, at time: TimeInterval) -> [SystemRequest] {
        var requests: [SystemRequest] = []
        for effect in engine.handle(action, at: time) {
            switch effect {
            case .insert(let text): proxy.insert(text)
            case .deleteBackward: proxy.deleteBackward()
            case .advanceToNextKeyboard: requests.append(.advanceToNextKeyboard)
            case .dismissKeyboard: requests.append(.dismissKeyboard)
            }
        }
        textDidChange()
        return requests
    }

    public func moveCursor(by offset: Int) { proxy.moveCursor(by: offset) }

    /// Re-reads the field's context into the engine; call when the host reports a text or selection change.
    public func textDidChange() {
        engine.contextDidChange(TextContext(before: proxy.textBeforeCursor, mode: proxy.capitalization))
    }

    /// New shared settings (re-read each time the keyboard appears); page and shift state are kept.
    public func settingsDidChange(_ settings: SharedSettings) {
        emoji = EmojiSession(settings: settings)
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
