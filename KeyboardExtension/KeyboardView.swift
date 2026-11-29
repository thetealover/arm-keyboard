import UIKit
import KeyboardCore

protocol KeyboardViewDelegate: AnyObject {
    func keyboardView(_ view: KeyboardView, didCommit key: Key)
    func keyboardView(_ view: KeyboardView, didPress key: Key)    // touch-down, for feedback
    func keyboardView(_ view: KeyboardView, didCommitAlternate action: KeyAction)
    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int)
    func keyboardViewDidRepeatDelete(_ view: KeyboardView)
    /// Touches on the globe and emoji keys go to the system's input-mode handling.
    func keyboardView(_ view: KeyboardView, forwardSystemSwitchTouch event: UIEvent)
}

/// One touch surface that draws every key itself. It knows nothing about Armenian:
/// it draws the layout it is given and reports key actions.
///
/// Drawing is split for speed: the resting key caps are rendered once into the view's layer contents
/// (re-rendered only when what they show changes), and a transparent overlay redraws just the pressed key,
/// the pop-up and any menu on each touch.
final class KeyboardView: UIView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }

    weak var delegate: KeyboardViewDelegate?

    private var layout = PageLayout(columns: 11, rows: [])
    private var metrics = KeyboardMetrics.standard(device: .phone, isLandscape: false)
    private var labels: (Key) -> String? = { _ in nil }
    private var shift: ShiftState = .off
    private var returnLabel: String?
    private var isDark = false

    private var frames: [KeyFrame] = []
    private var highlighted: Key?
    private var tracker = TouchTracker()
    private var touchIDs: [UITouch: Int] = [:]
    private var nextTouchID = 0
    private var lastBoundsSize: CGSize = .zero

    // Long press, delete repeat, cursor drag, alternates menu
    private static let holdDelay: TimeInterval = 0.4
    private static let cursorStep: CGFloat = 9
    private var holdTimers: [Int: Timer] = [:]
    private var deleteTimer: Timer?
    private var deleteTouchID: Int?
    private var deleteStart: CFTimeInterval = 0
    private var cursorDragTouchID: Int?
    private var cursorAnchorX: CGFloat = 0
    private var alternatesTouchID: Int?
    private var alternates: (items: [KeyAction], cells: [CGRect], selection: Int?)?
    /// What a hold just typed; the pop-up shows it until the highlight clears.
    private var heldOutput: KeyAction?
    private var systemSwitchTouches: Set<UITouch> = []

    /// Bumped by `cancelInteraction()`. Touch handling compares it across delegate calls, because a delegate
    /// (the controller switching pages on a rollover commit) can cancel everything re-entrantly mid-touch.
    private var interactionGeneration = 0

    private let overlay = OverlayView()
    /// Everything the cached key caps depend on; the caps are re-rendered only when this changes.
    private struct CapsState: Equatable {
        var size: CGSize, scale: CGFloat, isPad: Bool, isDark: Bool
        var layout: PageLayout, shift: ShiftState, returnLabel: String?, labels: [String?]
    }
    private var renderedCaps: CapsState?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isOpaque = false
        backgroundColor = .clear
        overlay.owner = self
        overlay.isUserInteractionEnabled = false
        overlay.isOpaque = false
        overlay.backgroundColor = .clear
        overlay.contentMode = .redraw
        addSubview(overlay)
        // Display scale or idiom changes invalidate the cached caps.
        registerForTraitChanges([UITraitDisplayScale.self, UITraitUserInterfaceIdiom.self]) { (self: Self, _) in
            self.renderCapsIfNeeded()
        }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(layout: PageLayout, metrics: KeyboardMetrics, labels: @escaping (Key) -> String?,
                   shift: ShiftState, returnLabel: String?, isDark: Bool) {
        self.layout = layout
        self.metrics = metrics
        self.labels = labels
        self.shift = shift
        self.returnLabel = returnLabel
        self.isDark = isDark
        recomputeFrames()
        renderCapsIfNeeded()
        overlay.setNeedsDisplay()
    }

    // MARK: Geometry

    /// The row pitch follows the view height so pages with fewer rows (numbers, symbols) fill the same height.
    private func recomputeFrames() {
        var m = metrics
        let available = bounds.height - m.topMargin - m.bottomMargin
        if available > 0, !layout.rows.isEmpty { m.rowPitch = available / CGFloat(layout.rows.count) }
        frames = KeyGeometry.frames(for: layout, in: bounds.size, metrics: m,
                                    maxKeyHeight: metrics.rowPitch - metrics.gap)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastBoundsSize {
            lastBoundsSize = bounds.size
            cancelInteraction()
        }
        overlay.frame = bounds
        recomputeFrames()
        renderCapsIfNeeded()
        overlay.setNeedsDisplay()
    }

    private func renderCapsIfNeeded() {
        let scale = traitCollection.displayScale > 0 ? traitCollection.displayScale : 2
        let state = CapsState(size: bounds.size, scale: scale, isPad: isPad, isDark: isDark, layout: layout,
                              shift: shift, returnLabel: returnLabel, labels: frames.map { labels($0.key) })
        guard state != renderedCaps else { return }
        renderedCaps = state
        guard bounds.width > 0, bounds.height > 0 else { layer.contents = nil; return }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        let image = UIGraphicsImageRenderer(bounds: bounds, format: format).image { _ in
            for keyFrame in frames { drawKey(keyFrame, pressed: false) }
        }
        layer.contents = image.cgImage
        layer.contentsScale = scale
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { cancelInteraction() }
    }

    /// Cancels every touch and stops every timer. Nothing is committed.
    func cancelInteraction() {
        interactionGeneration += 1
        apply(tracker.cancelAll())
        touchIDs.removeAll()
        systemSwitchTouches.removeAll()
        stopAllTimers()
    }

    private func stopAllTimers() {
        holdTimers.values.forEach { $0.invalidate() }
        holdTimers.removeAll()
        deleteTimer?.invalidate()
        deleteTimer = nil
        deleteTouchID = nil
    }

    // MARK: Touches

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
        guard let hit = KeyGeometry.nearest(to: point, in: frames) else { return nil }
        let generation = interactionGeneration
        apply(tracker.began(id, on: hit.key), touchID: id, x: point.x)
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
            if id == alternatesTouchID {
                apply(tracker.movedOverAlternate(id, index: alternateIndex(at: point)), touchID: id)
            } else if id == cursorDragTouchID {
                dragCursor(to: point.x)
            } else if let hit = KeyGeometry.nearest(to: point, in: frames) {
                let outputs = tracker.moved(id, to: hit.key)
                apply(outputs, touchID: id)
                if !outputs.isEmpty { scheduleHold(for: id) }   // restart the long-press clock on the new key
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = touchIDs.removeValue(forKey: touch) else { continue }
            if systemSwitchTouches.remove(touch) != nil, let event {
                delegate?.keyboardView(self, forwardSystemSwitchTouch: event)
            }
            stopTimers(for: id)
            apply(tracker.ended(id), touchID: id)
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = touchIDs.removeValue(forKey: touch) else { continue }
            systemSwitchTouches.remove(touch)
            stopTimers(for: id)
            apply(tracker.cancelled(id), touchID: id)
        }
    }

    private func apply(_ outputs: [TouchTracker.Output], touchID: Int? = nil, x: CGFloat = 0) {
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
                cursorAnchorX = x
            case .endCursorDrag:
                cursorDragTouchID = nil
            case .showHeldOutput(let action):
                heldOutput = action   // the controller's didCommitAlternate already plays the feedback
            }
        }
        overlay.setNeedsDisplay()
    }

    // MARK: Timers

    private func scheduleHold(for id: Int) {
        holdTimers[id]?.invalidate()
        let timer = Timer(timeInterval: Self.holdDelay, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.holdTimers[id] = nil
            // The tracker ignores the call unless this touch is still active on a key that cares.
            self.apply(self.tracker.heldLongEnough(id), touchID: id, x: self.lastX(of: id))
        }
        RunLoop.main.add(timer, forMode: .common)
        holdTimers[id] = timer
    }

    private func lastX(of id: Int) -> CGFloat {
        touchIDs.first { $0.value == id }?.key.location(in: self).x ?? 0
    }

    private func stopTimers(for id: Int) {
        holdTimers[id]?.invalidate()
        holdTimers[id] = nil
        if deleteTouchID == id {
            deleteTimer?.invalidate()
            deleteTimer = nil
            deleteTouchID = nil
        }
    }

    private func startDeleteRepeat(for id: Int) {
        deleteTimer?.invalidate()
        deleteTouchID = id
        deleteStart = CACurrentMediaTime()
        scheduleDeleteTick(after: DeleteRepeat.initialDelay)
    }

    private func scheduleDeleteTick(after delay: TimeInterval) {
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            guard let self, self.deleteTouchID != nil else { return }
            self.delegate?.keyboardViewDidRepeatDelete(self)
            let held = CACurrentMediaTime() - self.deleteStart
            self.scheduleDeleteTick(after: DeleteRepeat.interval(heldFor: held))
        }
        RunLoop.main.add(timer, forMode: .common)
        deleteTimer = timer
    }

    // MARK: Cursor drag and alternates

    private func dragCursor(to x: CGFloat) {
        while abs(x - cursorAnchorX) >= Self.cursorStep {
            let direction: CGFloat = x > cursorAnchorX ? 1 : -1
            cursorAnchorX += direction * Self.cursorStep
            delegate?.keyboardView(self, didMoveCursorBy: Int(direction))
        }
    }

    private func showAlternates(for key: Key, items: [KeyAction], touchID: Int?) {
        guard let keyFrame = frames.first(where: { $0.key == key }) else { return }
        let cells = KeyGeometry.menuCells(count: items.count, above: keyFrame.frame, in: bounds)
        alternates = (items, cells, nil)
        alternatesTouchID = touchID
    }

    private func alternateIndex(at point: CGPoint) -> Int? {
        guard let cells = alternates?.cells, let first = cells.first else { return nil }
        // Anywhere over the strip, or within 12 pt of it, selects the nearest cell.
        let strip = cells.reduce(first) { $0.union($1) }.insetBy(dx: 0, dy: -12)
        guard strip.contains(point) else { return nil }
        func distance(_ r: CGRect) -> CGFloat {
            let dx = max(r.minX - point.x, 0, point.x - r.maxX), dy = max(r.minY - point.y, 0, point.y - r.maxY)
            return dx * dx + dy * dy
        }
        return cells.indices.min { distance(cells[$0]) < distance(cells[$1]) }
    }

    // MARK: Drawing

    private var isPad: Bool { traitCollection.userInterfaceIdiom == .pad }

    private func isFunctionKey(_ key: Key) -> Bool {
        switch key.action {
        case .shift, .backspace, .switchPage, .nextKeyboard, .emojiKeyboard, .returnKey, .dismissKeyboard: true
        case .letter, .symbol, .space: false
        }
    }

    private var letterColor: UIColor { isDark ? UIColor(white: 0.42, alpha: 1) : .white }
    private var functionColor: UIColor {
        isDark ? UIColor(white: 0.27, alpha: 1) : UIColor(red: 0.68, green: 0.71, blue: 0.75, alpha: 1)
    }
    private var shadowColor: UIColor { UIColor(white: 0, alpha: isDark ? 0.5 : 0.3) }
    private var textColor: UIColor { isDark ? .white : .black }

    /// Called by the overlay: only what changes with touches.
    fileprivate func drawOverlay() {
        if let key = highlighted, let keyFrame = frames.first(where: { $0.key == key }) {
            drawKey(keyFrame, pressed: true)
        }
        if cursorDragTouchID != nil, let space = frames.first(where: { $0.key.action == .space }) {
            drawKey(space, pressed: true)   // dimmed while dragging the cursor
        }
        drawPopup()
        drawAlternates()
    }

    private var letterFontSize: CGFloat { isPad ? 26 : 22 }

    /// Enlarged preview of the pressed key, or of what a hold just typed. Letter previews are phone only;
    /// none for function keys, space or while a menu is open. Placed so the finger does not cover it.
    private func drawPopup() {
        guard alternates == nil, let key = highlighted, !isFunctionKey(key), key.action != .space,
              !isPad || heldOutput != nil,
              let keyFrame = frames.first(where: { $0.key == key }),
              let text = heldOutput.map({ labels(Key(id: "held", action: $0)) }) ?? labels(key) else { return }
        let cap = keyFrame.frame
        let rect = KeyGeometry.popupFrame(size: CGSize(width: cap.width * 1.3, height: cap.height * 1.5),
                                          for: cap, in: bounds)
        shadowColor.setFill()
        UIBezierPath(roundedRect: rect.offsetBy(dx: 0, dy: 1), cornerRadius: 8).fill()
        letterColor.setFill()
        UIBezierPath(roundedRect: rect, cornerRadius: 8).fill()
        drawText(text, in: rect, size: min(30, rect.height * 0.7), color: textColor)
    }

    private func drawAlternates() {
        guard let menu = alternates, let first = menu.cells.first else { return }
        let strip = menu.cells.reduce(first) { $0.union($1) }
        shadowColor.setFill()
        UIBezierPath(roundedRect: strip.offsetBy(dx: 0, dy: 1), cornerRadius: 8).fill()
        letterColor.setFill()
        UIBezierPath(roundedRect: strip, cornerRadius: 8).fill()
        for (index, cell) in menu.cells.enumerated() {
            let selected = menu.selection == index
            if selected {
                UIColor.systemBlue.setFill()
                UIBezierPath(roundedRect: cell.insetBy(dx: 3, dy: 3), cornerRadius: 6).fill()
            }
            let probe = Key(id: "alternate.\(index)", action: menu.items[index])
            drawText(labels(probe) ?? "", in: cell, size: min(letterFontSize, cell.height * 0.7),
                     color: selected ? .white : textColor)
        }
    }

    /// `pressed` draws the key in its touched state (or, for space, dimmed during a cursor drag).
    private func drawKey(_ keyFrame: KeyFrame, pressed: Bool) {
        let key = keyFrame.key
        let cap = keyFrame.frame
        let function = isFunctionKey(key)
        let isShiftOn = key.action == .shift && shift != .off

        var fill = function ? functionColor : letterColor
        if pressed { fill = function ? letterColor : functionColor }
        if isShiftOn { fill = .white }

        shadowColor.setFill()
        UIBezierPath(roundedRect: cap.offsetBy(dx: 0, dy: 1), cornerRadius: 5).fill()
        fill.setFill()
        UIBezierPath(roundedRect: cap, cornerRadius: 5).fill()

        let color: UIColor = isShiftOn ? .black : textColor
        if let symbol = symbolName(for: key), (key.action != .returnKey || returnLabel == nil) {
            drawSymbol(symbol, in: cap, color: color)
        } else if let text = (key.action == .returnKey ? returnLabel : labels(key)) {
            // Keys with a corner hint draw their letter 2 pt lower so the two never touch.
            drawText(text, in: key.hint == nil ? cap : cap.offsetBy(dx: 0, dy: 2),
                     size: function ? 16 : letterFontSize, color: color)
        }
        if let hint = key.hint { drawHint(hint, in: cap) }
    }

    private func symbolName(for key: Key) -> String? {
        switch key.action {
        case .shift: switch shift { case .off: "shift"; case .on: "shift.fill"; case .locked: "capslock.fill" }
        case .backspace: "delete.left"
        case .nextKeyboard: "globe"
        case .emojiKeyboard: "face.smiling"
        case .returnKey: "return"
        case .dismissKeyboard: "keyboard.chevron.compact.down"
        default: nil
        }
    }

    private func drawSymbol(_ name: String, in rect: CGRect, color: UIColor) {
        let config = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        guard let image = UIImage(systemName: name, withConfiguration: config)?
            .withTintColor(color, renderingMode: .alwaysOriginal) else { return }
        let size = image.size
        image.draw(in: CGRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2,
                              width: size.width, height: size.height))
    }

    /// Small secondary text in the cap's top-right corner, e.g. the digit a hold types.
    private func drawHint(_ hint: String, in cap: CGRect) {
        let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10),
                                                         .foregroundColor: textColor.withAlphaComponent(0.6)]
        let size = (hint as NSString).size(withAttributes: attributes)
        (hint as NSString).draw(at: CGPoint(x: cap.maxX - size.width - 3, y: cap.minY + 1), withAttributes: attributes)
    }

    /// Centred text, shrunk if needed so it keeps 3 pt clear of the rect's sides (e.g. shifted "Եվ").
    private func drawText(_ text: String, in rect: CGRect, size: CGFloat, color: UIColor) {
        var attributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size), .foregroundColor: color]
        var textSize = (text as NSString).size(withAttributes: attributes)
        let available = rect.width - 6
        if textSize.width > available, available > 0 {
            attributes[.font] = UIFont.systemFont(ofSize: size * available / textSize.width)
            textSize = (text as NSString).size(withAttributes: attributes)
        }
        (text as NSString).draw(at: CGPoint(x: rect.midX - textSize.width / 2, y: rect.midY - textSize.height / 2),
                                withAttributes: attributes)
    }
}

/// Transparent layer above the cached key caps; draws only touch-dependent content.
private final class OverlayView: UIView {
    weak var owner: KeyboardView?
    override func draw(_ rect: CGRect) { owner?.drawOverlay() }
}
