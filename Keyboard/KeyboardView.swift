import UIKit
import KeyboardCore

protocol KeyboardViewDelegate: AnyObject {
    func keyboardView(_ view: KeyboardView, didCommit key: Key)
    func keyboardView(_ view: KeyboardView, didPress key: Key)    // touch-down, for feedback
    func keyboardView(_ view: KeyboardView, didCommitAlternate action: KeyAction)
    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int)
    func keyboardViewDidRepeatDelete(_ view: KeyboardView)
}

/// One touch surface that draws every key itself. It knows nothing about Armenian:
/// it draws the layout it is given and reports key actions.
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

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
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
        setNeedsDisplay()
    }

    // MARK: Geometry

    /// The row pitch follows the view height so pages with fewer rows (numbers, symbols) fill the same height.
    private func recomputeFrames() {
        var m = metrics
        let available = bounds.height - m.topMargin - m.bottomMargin
        if available > 0, !layout.rows.isEmpty { m.rowPitch = available / CGFloat(layout.rows.count) }
        frames = KeyGeometry.frames(for: layout, in: bounds.size, metrics: m)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastBoundsSize {
            lastBoundsSize = bounds.size
            cancelInteraction()
        }
        recomputeFrames()
        setNeedsDisplay()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { cancelInteraction() }
    }

    /// Cancels every touch and stops every timer. Nothing is committed.
    func cancelInteraction() {
        apply(tracker.cancelAll())
        touchIDs.removeAll()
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
            guard let hit = KeyGeometry.nearest(to: touch.location(in: self), in: frames) else { continue }
            let id = nextTouchID
            nextTouchID += 1
            touchIDs[touch] = id
            apply(tracker.began(id, on: hit.key), touchID: id, x: touch.location(in: self).x)
            delegate?.keyboardView(self, didPress: hit.key)
            scheduleHold(for: id)
            if hit.key.action == .backspace { startDeleteRepeat(for: id) }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = touchIDs[touch] else { continue }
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
            stopTimers(for: id)
            apply(tracker.ended(id), touchID: id)
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = touchIDs.removeValue(forKey: touch) else { continue }
            stopTimers(for: id)
            apply(tracker.cancelled(id), touchID: id)
        }
    }

    private func apply(_ outputs: [TouchTracker.Output], touchID: Int? = nil, x: CGFloat = 0) {
        for output in outputs {
            switch output {
            case .highlight(let key):
                highlighted = key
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
            case .showHeldOutput:
                break
            }
        }
        setNeedsDisplay()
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
        let cellWidth = max(keyFrame.frame.width, 40)
        let cellHeight = keyFrame.frame.height
        let totalWidth = cellWidth * CGFloat(items.count)
        let x = min(max(keyFrame.frame.midX - totalWidth / 2, 0), max(bounds.width - totalWidth, 0))
        let y = max(keyFrame.frame.minY - cellHeight - 8, 0)
        let cells = items.indices.map { CGRect(x: x + cellWidth * CGFloat($0), y: y, width: cellWidth, height: cellHeight) }
        alternates = (items, cells, nil)
        alternatesTouchID = touchID
    }

    private func alternateIndex(at point: CGPoint) -> Int? {
        guard let cells = alternates?.cells else { return nil }
        return cells.firstIndex { $0.insetBy(dx: 0, dy: -12).contains(point) }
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

    override func draw(_ rect: CGRect) {
        for keyFrame in frames { drawKey(keyFrame) }
        drawPopup()
        drawAlternates()
    }

    /// Enlarged preview above the pressed key. Phone only; none for function keys, space or while a menu is open.
    private func drawPopup() {
        guard !isPad, alternates == nil, let key = highlighted, !isFunctionKey(key), key.action != .space,
              let keyFrame = frames.first(where: { $0.key == key }), let text = labels(key) else { return }
        let cap = keyFrame.frame
        let size = CGSize(width: cap.width * 1.3, height: cap.height * 1.6)
        let x = min(max(cap.midX - size.width / 2, 0), max(bounds.width - size.width, 0))
        let y = max(cap.minY - size.height, 0)       // row 0 has no room above: overlap the key instead
        let rect = CGRect(origin: CGPoint(x: x, y: y), size: size)
        shadowColor.setFill()
        UIBezierPath(roundedRect: rect.offsetBy(dx: 0, dy: 1), cornerRadius: 8).fill()
        letterColor.setFill()
        UIBezierPath(roundedRect: rect, cornerRadius: 8).fill()
        drawText(text, in: rect, size: 32, color: textColor)
    }

    private func drawAlternates() {
        guard let menu = alternates, let first = menu.cells.first, let last = menu.cells.last else { return }
        let strip = first.union(last)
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
            drawText(labels(probe) ?? "", in: cell, size: 24,
                     color: selected ? .white : textColor)
        }
    }

    private func drawKey(_ keyFrame: KeyFrame) {
        let key = keyFrame.key
        let cap = keyFrame.frame
        let function = isFunctionKey(key)
        let isShiftOn = key.action == .shift && shift != .off

        var fill = function ? functionColor : letterColor
        if highlighted == key { fill = function ? letterColor : functionColor }
        if isShiftOn { fill = .white }
        if key.action == .space, cursorDragTouchID != nil { fill = functionColor }   // dimmed while dragging the cursor

        shadowColor.setFill()
        UIBezierPath(roundedRect: cap.offsetBy(dx: 0, dy: 1), cornerRadius: 5).fill()
        fill.setFill()
        UIBezierPath(roundedRect: cap, cornerRadius: 5).fill()

        let color: UIColor = isShiftOn ? .black : textColor
        if let symbol = symbolName(for: key), (key.action != .returnKey || returnLabel == nil) {
            drawSymbol(symbol, in: cap, color: color)
        } else if let text = (key.action == .returnKey ? returnLabel : labels(key)) {
            let size: CGFloat = function ? 16 : (isPad ? 28 : 24)
            drawText(text, in: cap, size: size, color: color)
        }
    }

    private func symbolName(for key: Key) -> String? {
        switch key.action {
        case .shift: switch shift { case .off: "shift"; case .on: "shift.fill"; case .locked: "capslock.fill" }
        case .backspace: "delete.left"
        case .nextKeyboard: "globe"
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

    private func drawText(_ text: String, in rect: CGRect, size: CGFloat, color: UIColor) {
        let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size), .foregroundColor: color]
        let textSize = (text as NSString).size(withAttributes: attributes)
        (text as NSString).draw(at: CGPoint(x: rect.midX - textSize.width / 2, y: rect.midY - textSize.height / 2),
                                withAttributes: attributes)
    }
}
