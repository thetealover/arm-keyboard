import KeyboardCore
import UIKit

/// Touch handling: the tracker, hold and delete-repeat timers, cursor drag and long-press menus.
extension KeyboardView {
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let id = nextTouchID
            nextTouchID += 1
            touchIDs[touch] = id
            guard let hit = began(touchID: id, at: touch.location(in: self)) else { continue }
            if hit.action.isSystemKeyboardSwitch, let event {
                systemSwitchTouches.insert(touch)
                delegate?.keyboardView(self, forwardSystemSwitchTouch: event)
            }
        }
    }

    /// The touch-down work for one touch, by id (internal so tests can drive it without UITouch).
    /// Returns the key it landed on, or nil if there is none.
    @discardableResult
    func began(touchID id: Int, at point: CGPoint) -> Key? {
        if barHasWords, let slot = suggestionSlots.firstIndex(where: { $0.contains(point) }) {
            // The word the finger landed on; rolling over a held key below changes the bar.
            let word = suggestions[slot]
            let generation = interactionGeneration
            apply(tracker.rollOver())
            guard generation == interactionGeneration else { return nil }
            suggestionTouch = (id, slot, word, true)
            suggestionBar.setNeedsDisplay()
            return nil
        }
        guard let hit = KeyGeometry.nearest(to: point, in: frames) else { return nil }
        let generation = interactionGeneration
        apply(tracker.began(id, on: hit.key), touchID: id, point: point)
        delegate?.keyboardView(self, didPress: hit.key)
        // A commit above may have torn the interaction down; then this touch is no longer tracked
        // and must not start timers that nothing would stop.
        guard generation == interactionGeneration else { return nil }
        scheduleHold(for: id)
        if hit.key.action == .backspace { startDeleteRepeat(for: id) }
        return hit.key
    }

    /// True while backspace is auto-repeating (for tests).
    var isRepeatingDelete: Bool { deleteTimer != nil }

    /// The centre of the first key whose action matches (for tests).
    func center(of action: KeyAction) -> CGPoint? {
        frames.first { $0.key.action == action }.map { CGPoint(x: $0.frame.midX, y: $0.frame.midY) }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = touchIDs[touch] else { continue }
            if systemSwitchTouches.contains(touch), let event {
                delegate?.keyboardView(self, forwardSystemSwitchTouch: event)
            }
            let point = touch.location(in: self)
            if let bar = suggestionTouch, bar.id == id {
                suggestionTouch?.inside = suggestionSlots[bar.slot].contains(point)
                suggestionBar.setNeedsDisplay()
            } else if id == alternatesTouchID {
                apply(tracker.movedOverAlternate(id, index: alternateIndex(at: point)), touchID: id)
            } else if id == cursorDragTouchID {
                dragCursor(to: point)
            } else if let hit = KeyGeometry.nearest(to: point, in: frames) {
                let outputs = tracker.moved(id, to: hit.key)
                apply(outputs, touchID: id)
                if !outputs.isEmpty { scheduleHold(for: id) }  // restart the long-press clock on the new key
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = touchIDs.removeValue(forKey: touch) else { continue }
            if systemSwitchTouches.remove(touch) != nil, let event {
                delegate?.keyboardView(self, forwardSystemSwitchTouch: event)
            }
            ended(touchID: id, at: touch.location(in: self))
        }
    }

    /// The lift of one touch, by id (internal so tests can drive it without UITouch). A bar touch picks its word
    /// when it lifts inside the slot it began in.
    func ended(touchID id: Int, at point: CGPoint) {
        if let bar = suggestionTouch, bar.id == id {
            suggestionTouch = nil
            suggestionBar.setNeedsDisplay()
            if suggestionSlots[bar.slot].contains(point), let word = bar.word {
                delegate?.keyboardView(self, didPickSuggestion: word)
            }
            return
        }
        stopTimers(for: id)
        apply(tracker.ended(id), touchID: id)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = touchIDs.removeValue(forKey: touch) else { continue }
            systemSwitchTouches.remove(touch)
            if suggestionTouch?.id == id {
                suggestionTouch = nil
                suggestionBar.setNeedsDisplay()
                continue
            }
            stopTimers(for: id)
            apply(tracker.cancelled(id), touchID: id)
        }
    }

    func apply(_ outputs: [TouchTracker.Output], touchID: Int? = nil, point: CGPoint = .zero) {
        for output in outputs {
            switch output {
            case .highlight(let key):
                highlighted = key
                heldOutput = nil
            case .commit(let key):
                delegate?.keyboardView(self, didCommit: key)
            case .commitAlternate(let action):
                delegate?.keyboardView(self, didCommitAlternate: action)
            case .showAlternates(let key, let items):
                showAlternates(for: key, items: items, touchID: touchID)
            case .selectAlternate(let index):
                alternates?.selection = index
            case .hideAlternates:
                alternates = nil
                alternatesTouchID = nil
            case .beginCursorDrag:
                cursorDragTouchID = touchID
                cursorAnchor = point
                delegate?.keyboardViewDidBeginCursorDrag(self)
            case .endCursorDrag:
                cursorDragTouchID = nil
            case .showHeldOutput(let action):
                heldOutput = action  // the controller's didCommitAlternate already plays the feedback
            }
        }
        overlay.setNeedsDisplay()
    }

    // MARK: Timers

    func scheduleHold(for id: Int) {
        holdTimers[id]?.invalidate()
        let timer = Timer(timeInterval: Self.holdDelay, repeats: false) { [weak self] _ in
            // Timers added to RunLoop.main fire on the main thread.
            MainActor.assumeIsolated {
                guard let self else { return }
                self.holdTimers[id] = nil
                // The tracker ignores the call unless this touch is still active on a key that cares.
                self.apply(self.tracker.heldLongEnough(id), touchID: id, point: self.lastPoint(of: id))
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        holdTimers[id] = timer
    }

    func lastPoint(of id: Int) -> CGPoint {
        touchIDs.first { $0.value == id }?.key.location(in: self) ?? .zero
    }

    func stopTimers(for id: Int) {
        holdTimers[id]?.invalidate()
        holdTimers[id] = nil
        if deleteTouchID == id {
            deleteTimer?.invalidate()
            deleteTimer = nil
            deleteTouchID = nil
        }
    }

    func startDeleteRepeat(for id: Int) {
        deleteTimer?.invalidate()
        deleteTouchID = id
        deleteStart = CACurrentMediaTime()
        scheduleDeleteTick(after: DeleteRepeat.initialDelay)
    }

    func scheduleDeleteTick(after delay: TimeInterval) {
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            // Timers added to RunLoop.main fire on the main thread.
            MainActor.assumeIsolated {
                guard let self, self.deleteTouchID != nil else { return }
                self.delegate?.keyboardViewDidRepeatDelete(self)
                let held = CACurrentMediaTime() - self.deleteStart
                self.scheduleDeleteTick(after: DeleteRepeat.interval(heldFor: held))
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        deleteTimer = timer
    }

    // MARK: Cursor drag and alternates

    /// Sideways: one character per `cursorStep`. Up and down: one line per `cursorLineStep` (the session moves
    /// only across lines ended by Return; see `CursorDrag`).
    func dragCursor(to point: CGPoint) {
        while abs(point.x - cursorAnchor.x) >= Self.cursorStep {
            let direction: CGFloat = point.x > cursorAnchor.x ? 1 : -1
            cursorAnchor.x += direction * Self.cursorStep
            delegate?.keyboardView(self, didMoveCursorBy: Int(direction))
        }
        while abs(point.y - cursorAnchor.y) >= Self.cursorLineStep {
            let direction: CGFloat = point.y > cursorAnchor.y ? 1 : -1
            cursorAnchor.y += direction * Self.cursorLineStep
            delegate?.keyboardView(self, didMoveCursorLines: Int(direction))
        }
    }

    func showAlternates(for key: Key, items: [KeyAction], touchID: Int?) {
        guard let keyFrame = frames.first(where: { $0.key == key }) else { return }
        let cells = KeyGeometry.menuCells(count: items.count, above: keyFrame.frame, in: bounds)
        alternates = (items, cells, nil)
        alternatesTouchID = touchID
    }

    func alternateIndex(at point: CGPoint) -> Int? {
        guard let cells = alternates?.cells, let first = cells.first else { return nil }
        // Anywhere over the strip, or within 12 pt of it, selects the nearest cell.
        let strip = cells.reduce(first) { $0.union($1) }.insetBy(dx: 0, dy: -12)
        guard strip.contains(point) else { return nil }
        func distance(_ r: CGRect) -> CGFloat {
            let dx = max(r.minX - point.x, 0, point.x - r.maxX)
            let dy = max(r.minY - point.y, 0, point.y - r.maxY)
            return dx * dx + dy * dy
        }
        return cells.indices.min { distance(cells[$0]) < distance(cells[$1]) }
    }
}
