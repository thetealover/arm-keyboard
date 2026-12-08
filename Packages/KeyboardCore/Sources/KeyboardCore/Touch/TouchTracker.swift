import Foundation

/// Pure touch state machine. One instance per keyboard view. Touch IDs are opaque.
public struct TouchTracker {
    public init() {}

    public enum Output: Equatable, Sendable {
        case highlight(Key?)
        case commit(Key)
        case showAlternates(Key, [KeyAction])
        case selectAlternate(Int?)
        case commitAlternate(KeyAction)
        case hideAlternates
        case beginCursorDrag, endCursorDrag
        /// A hold typed this action; the view shows it in the pop-up until the highlight clears.
        case showHeldOutput(KeyAction)
    }

    private enum Mode: Equatable {
        case normal
        case alternates(selection: Int?)
        case cursorDrag
        /// A hold already typed this touch's output; nothing more happens until it lifts.
        case spent
    }

    private struct Touch {
        var key: Key
        /// True once the key needs no commit on lift: delivered by rollover, on touch-down (backspace),
        /// or never committed by us at all (system keyboard switches, which the view hands to the system).
        var committed = false
        var mode = Mode.normal
    }
    private var touches: [Int: Touch] = [:]
    /// The touch whose key is drawn highlighted. Only it may clear the highlight.
    private var highlightOwner: Int?

    public var activeKey: Key? { highlightOwner.flatMap { touches[$0]?.key } }

    public mutating func began(_ id: Int, on key: Key) -> [Output] {
        // Rollover: a new finger commits whichever key is still pending.
        var out = rollOver()
        var touch = Touch(key: key)
        if key.action == .backspace {
            touch.committed = true
            out.append(.commit(key))
        } else if key.action.isSystemKeyboardSwitch {
            touch.committed = true
        }
        touches[id] = touch
        highlightOwner = id
        out.append(.highlight(key))
        return out
    }

    /// Commits every key still pending, as a new finger does; for a finger that lands outside the keys (the
    /// suggestion bar), so two-thumb typing keeps its order.
    public mutating func rollOver() -> [Output] {
        var out: [Output] = []
        for (id, touch) in touches where !touch.committed && touch.mode == .normal {
            out.append(.commit(touch.key))
            touches[id]?.committed = true
        }
        return out
    }

    public mutating func moved(_ id: Int, to key: Key) -> [Output] {
        guard var touch = touches[id], !touch.committed, touch.mode == .normal, touch.key != key else { return [] }
        touch.key = key
        touches[id] = touch
        return highlightOwner == id ? [.highlight(key)] : []
    }

    /// Called by the view 0.4 s after a touch lands, if that touch is still the active one on the same key.
    public mutating func heldLongEnough(_ id: Int) -> [Output] {
        guard var touch = touches[id], !touch.committed, touch.mode == .normal else { return [] }
        if touch.key.action == .space {
            touch.mode = .cursorDrag
            touches[id] = touch
            return [.beginCursorDrag]
        }
        switch touch.key.longPress {
        case .none:
            return []
        case .immediate(let action):
            touch.mode = .spent
            touches[id] = touch
            return [.commitAlternate(action), .showHeldOutput(action)]
        case .menu(let items):
            guard !items.isEmpty else { return [] }
            touch.mode = .alternates(selection: nil)
            touches[id] = touch
            return [.showAlternates(touch.key, items)]
        }
    }

    /// While alternates are shown, moves report the index under the finger (nil when outside the menu).
    public mutating func movedOverAlternate(_ id: Int, index: Int?) -> [Output] {
        guard var touch = touches[id], case .alternates(let current) = touch.mode, current != index else { return [] }
        touch.mode = .alternates(selection: index)
        touches[id] = touch
        return [.selectAlternate(index)]
    }

    public mutating func ended(_ id: Int) -> [Output] {
        guard let touch = touches.removeValue(forKey: id) else { return [] }
        switch touch.mode {
        case .alternates(let selection):
            var out: [Output] = []
            if let selection, case .menu(let items) = touch.key.longPress, items.indices.contains(selection) {
                out.append(.commitAlternate(items[selection]))
            }
            return out + [.hideAlternates] + releaseHighlight(id)
        case .cursorDrag:
            return [.endCursorDrag] + releaseHighlight(id)
        case .spent:
            return releaseHighlight(id)
        case .normal:
            return (touch.committed ? [] : [.commit(touch.key)]) + releaseHighlight(id)
        }
    }

    public mutating func cancelled(_ id: Int) -> [Output] {
        guard let touch = touches.removeValue(forKey: id) else { return [] }
        switch touch.mode {
        case .alternates: return [.hideAlternates] + releaseHighlight(id)
        case .cursorDrag: return [.endCursorDrag] + releaseHighlight(id)
        case .normal, .spent: return releaseHighlight(id)
        }
    }

    public mutating func cancelAll() -> [Output] {
        let all = Array(touches.values)
        touches.removeAll()
        highlightOwner = nil
        guard !all.isEmpty else { return [] }
        var out: [Output] = []
        if all.contains(where: { if case .alternates = $0.mode { true } else { false } }) {
            out.append(.hideAlternates)
        }
        if all.contains(where: { $0.mode == .cursorDrag }) { out.append(.endCursorDrag) }
        return out + [.highlight(nil)]
    }

    private mutating func releaseHighlight(_ id: Int) -> [Output] {
        guard highlightOwner == id else { return [] }
        highlightOwner = nil
        return [.highlight(nil)]
    }
}
