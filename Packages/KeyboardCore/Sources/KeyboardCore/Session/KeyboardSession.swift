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
    /// The app's Auto-capitalisation toggle; when off, the field is treated as asking for no capitals.
    private var autoCapitalization: Bool
    private var cursorDrag = CursorDrag(before: nil, after: nil)

    public init(proxy: TextProxy, settings: SharedSettings) {
        self.proxy = proxy
        self.emoji = EmojiSession(settings: settings)
        self.autoCapitalization = settings.autoCapitalization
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

    /// Re-reads the field's context into the engine; call when the host reports a text or selection change.
    public func textDidChange() {
        let mode = autoCapitalization ? proxy.capitalization : .none
        engine.contextDidChange(TextContext(before: proxy.textBeforeCursor, mode: mode))
    }

    /// New shared settings (re-read each time the keyboard appears); page and shift state are kept.
    public func settingsDidChange(_ settings: SharedSettings) {
        emoji = EmojiSession(settings: settings)
        autoCapitalization = settings.autoCapitalization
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
