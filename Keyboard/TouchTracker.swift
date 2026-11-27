import KeyboardCore

/// Pure touch state machine. One instance per keyboard view. Touch IDs are opaque.
struct TouchTracker {
    enum Output: Equatable {
        case highlight(Key?), commit(Key)
        case showAlternates(Key, [KeyAction]), selectAlternate(Int?), commitAlternate(KeyAction), hideAlternates
        case beginCursorDrag, endCursorDrag
    }

    private enum Mode: Equatable {
        case normal
        case alternates(selection: Int?)
        case cursorDrag
    }

    private struct Touch {
        var key: Key
        /// True once the key was delivered early: by rollover, or on touch-down for backspace.
        var committed = false
        var mode = Mode.normal
    }
    private var touches: [Int: Touch] = [:]

    /// The key under the one finger that has not yet been committed.
    var activeKey: Key? { touches.values.first { !$0.committed }?.key }

    mutating func began(_ id: Int, on key: Key) -> [Output] {
        var out: [Output] = []
        // Rollover: a new finger commits whichever key is still pending.
        for (otherID, touch) in touches where !touch.committed && touch.mode == .normal && otherID != id {
            out.append(.commit(touch.key))
            touches[otherID]?.committed = true
        }
        var touch = Touch(key: key)
        if key.action == .backspace {
            touch.committed = true
            out.append(.commit(key))
        }
        touches[id] = touch
        out.append(.highlight(key))
        return out
    }

    mutating func moved(_ id: Int, to key: Key) -> [Output] {
        guard var touch = touches[id], !touch.committed, touch.mode == .normal, touch.key != key else { return [] }
        touch.key = key
        touches[id] = touch
        return [.highlight(key)]
    }

    /// Called by the view 0.4 s after a touch lands, if that touch is still the active one on the same key.
    mutating func heldLongEnough(_ id: Int) -> [Output] {
        guard var touch = touches[id], !touch.committed, touch.mode == .normal else { return [] }
        if touch.key.action == .space {
            touch.mode = .cursorDrag
            touches[id] = touch
            return [.beginCursorDrag]
        }
        guard case .menu(let items) = touch.key.longPress, !items.isEmpty else { return [] }
        touch.mode = .alternates(selection: nil)
        touches[id] = touch
        return [.showAlternates(touch.key, items)]
    }

    /// While alternates are shown, moves report the index under the finger (nil when outside the menu).
    mutating func movedOverAlternate(_ id: Int, index: Int?) -> [Output] {
        guard var touch = touches[id], case .alternates(let current) = touch.mode, current != index else { return [] }
        touch.mode = .alternates(selection: index)
        touches[id] = touch
        return [.selectAlternate(index)]
    }

    mutating func ended(_ id: Int) -> [Output] {
        guard let touch = touches.removeValue(forKey: id) else { return [] }
        switch touch.mode {
        case .alternates(let selection):
            var out: [Output] = []
            if let selection, case .menu(let items) = touch.key.longPress, items.indices.contains(selection) {
                out.append(.commitAlternate(items[selection]))
            }
            return out + [.hideAlternates, .highlight(nil)]
        case .cursorDrag:
            return [.endCursorDrag, .highlight(nil)]
        case .normal:
            if !touch.committed { return [.commit(touch.key), .highlight(nil)] }
            return ownsHighlight(touch) ? [.highlight(nil)] : []
        }
    }

    mutating func cancelled(_ id: Int) -> [Output] {
        guard let touch = touches.removeValue(forKey: id) else { return [] }
        return teardown(touch)
    }

    mutating func cancelAll() -> [Output] {
        let all = Array(touches.values)
        touches.removeAll()
        guard !all.isEmpty else { return [] }
        var out: [Output] = []
        if all.contains(where: { if case .alternates = $0.mode { true } else { false } }) { out.append(.hideAlternates) }
        if all.contains(where: { $0.mode == .cursorDrag }) { out.append(.endCursorDrag) }
        return out + [.highlight(nil)]
    }

    private func teardown(_ touch: Touch) -> [Output] {
        switch touch.mode {
        case .alternates: [.hideAlternates, .highlight(nil)]
        case .cursorDrag: [.endCursorDrag, .highlight(nil)]
        case .normal: !touch.committed || ownsHighlight(touch) ? [.highlight(nil)] : []
        }
    }

    /// A touch committed on touch-down (backspace) still owns the highlight when it lifts;
    /// one committed by rollover has already lost it to the newer finger.
    private func ownsHighlight(_ touch: Touch) -> Bool {
        touch.committed && touch.key.action == .backspace
    }
}
