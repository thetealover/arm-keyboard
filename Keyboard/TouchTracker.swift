import KeyboardCore

/// Pure touch state machine. One instance per keyboard view. Touch IDs are opaque.
struct TouchTracker {
    enum Output: Equatable { case highlight(Key?), commit(Key) }

    private struct Touch {
        var key: Key
        /// True once a rollover commit has already delivered this touch's key.
        var committed = false
    }
    private var touches: [Int: Touch] = [:]

    /// The key under the one finger that has not yet been committed.
    var activeKey: Key? { touches.values.first { !$0.committed }?.key }

    mutating func began(_ id: Int, on key: Key) -> [Output] {
        var out: [Output] = []
        // Rollover: a new finger commits whichever key is still pending.
        for (otherID, touch) in touches where !touch.committed && otherID != id {
            out.append(.commit(touch.key))
            touches[otherID]?.committed = true
        }
        touches[id] = Touch(key: key)
        out.append(.highlight(key))
        return out
    }

    mutating func moved(_ id: Int, to key: Key) -> [Output] {
        guard var touch = touches[id], !touch.committed, touch.key != key else { return [] }
        touch.key = key
        touches[id] = touch
        return [.highlight(key)]
    }

    mutating func ended(_ id: Int) -> [Output] {
        guard let touch = touches.removeValue(forKey: id) else { return [] }
        return touch.committed ? [] : [.commit(touch.key), .highlight(nil)]
    }

    mutating func cancelled(_ id: Int) -> [Output] {
        guard let touch = touches.removeValue(forKey: id) else { return [] }
        return touch.committed ? [] : [.highlight(nil)]
    }

    mutating func cancelAll() -> [Output] {
        let hadTouches = !touches.isEmpty
        touches.removeAll()
        return hadTouches ? [.highlight(nil)] : []
    }
}
