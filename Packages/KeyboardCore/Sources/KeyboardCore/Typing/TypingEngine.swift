import Foundation

public enum ShiftState: Equatable, Sendable { case off, on, locked }

public struct KeyboardState: Equatable, Sendable {
    public var page: Page
    public var shift: ShiftState
    /// The emoji page is open (over whatever `page` was).
    public var showsEmoji: Bool
    public init(page: Page, shift: ShiftState, showsEmoji: Bool = false) {
        self.page = page
        self.shift = shift
        self.showsEmoji = showsEmoji
    }
}

public enum Effect: Equatable, Sendable {
    case insert(String)
    case deleteBackward, advanceToNextKeyboard, dismissKeyboard
}

public struct TypingEngine: Sendable {
    public static let doubleTapInterval: TimeInterval = 0.3

    public private(set) var state = KeyboardState(page: .letters, shift: .off)
    /// Time of the previous shift tap, while no other action has happened since.
    private var lastShiftTap: TimeInterval?
    /// True while `.on` was set by auto-capitalisation rather than by a user tap.
    private(set) var isShiftAutomatic = false
    /// The context last passed to `contextDidChange`.
    var lastContext: TextContext?

    mutating func setAutomaticShift(_ on: Bool) {
        state.shift = on ? .on : .off
        isShiftAutomatic = on
    }

    public init() {}

    public mutating func handle(_ action: KeyAction, at time: TimeInterval) -> [Effect] {
        if action == .shift {
            tapShift(at: time)
            return []
        }
        lastShiftTap = nil
        switch action {
        case .letter(let letter):
            let out = output(for: letter)
            if state.shift == .on {
                state.shift = .off
                isShiftAutomatic = false
            }
            return [.insert(out)]
        case .symbol(let s):
            return [.insert(s)]
        case .space:
            if state.page != .letters { state.page = .letters }
            return [.insert(" ")]
        case .returnKey:
            return [.insert("\n")]
        case .backspace:
            // ու is one letter on one key, so one backspace takes both characters (owner, 2026-12-08). With a
            // selection, backspace deletes only the selection.
            if let context = lastContext, !context.hasSelection, let before = context.before,
                before.suffix(2).lowercased() == "ու"
            {
                return [.deleteBackward, .deleteBackward]
            }
            return [.deleteBackward]
        case .nextKeyboard:
            return [.advanceToNextKeyboard]
        case .emojiKeyboard:
            state.showsEmoji = true
            return []
        case .dismissKeyboard:
            return [.dismissKeyboard]
        case .switchPage(let page):
            state.page = page
            state.showsEmoji = false
            return []
        case .shift:
            return []  // handled above
        }
    }

    private mutating func tapShift(at time: TimeInterval) {
        isShiftAutomatic = false
        if state.shift == .locked {
            state.shift = .off
            lastShiftTap = nil
        } else if let last = lastShiftTap, time - last < Self.doubleTapInterval {
            state.shift = .locked
            lastShiftTap = nil
        } else {
            state.shift = (state.shift == .off) ? .on : .off
            lastShiftTap = time
        }
    }

    public func output(for letter: Letter) -> String {
        switch state.shift {
        case .off: letter.lower
        case .on: letter.title
        case .locked: letter.upper
        }
    }

    public func label(for key: Key) -> String? {
        switch key.action {
        case .letter(let letter): output(for: letter)
        case .symbol(let s): s
        case .switchPage(.numbers): "?123"
        case .switchPage(.symbols): "=\\<"
        case .switchPage(.letters): "ԱԲԳ"
        case .space: "Հայերեն"
        default: nil
        }
    }
}
