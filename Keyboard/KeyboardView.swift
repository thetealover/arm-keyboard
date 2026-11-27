import UIKit
import KeyboardCore

protocol KeyboardViewDelegate: AnyObject {
    func keyboardView(_ view: KeyboardView, didCommit key: Key)
    func keyboardView(_ view: KeyboardView, didPress key: Key)    // touch-down, for feedback
}

/// One touch surface that draws every key itself. It knows nothing about Armenian:
/// it draws the layout it is given and reports key actions.
final class KeyboardView: UIView {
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
            apply(tracker.cancelAll())
            touchIDs.removeAll()
        }
        recomputeFrames()
        setNeedsDisplay()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            apply(tracker.cancelAll())
            touchIDs.removeAll()
        }
    }

    // MARK: Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let hit = KeyGeometry.nearest(to: touch.location(in: self), in: frames) else { continue }
            let id = nextTouchID
            nextTouchID += 1
            touchIDs[touch] = id
            apply(tracker.began(id, on: hit.key))
            delegate?.keyboardView(self, didPress: hit.key)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = touchIDs[touch],
                  let hit = KeyGeometry.nearest(to: touch.location(in: self), in: frames) else { continue }
            apply(tracker.moved(id, to: hit.key))
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = touchIDs.removeValue(forKey: touch) else { continue }
            apply(tracker.ended(id))
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let id = touchIDs.removeValue(forKey: touch) else { continue }
            apply(tracker.cancelled(id))
        }
    }

    private func apply(_ outputs: [TouchTracker.Output]) {
        for output in outputs {
            switch output {
            case .highlight(let key):
                highlighted = key
                setNeedsDisplay()
            case .commit(let key):
                delegate?.keyboardView(self, didCommit: key)
            }
        }
    }

    // MARK: Drawing

    private var isPad: Bool { traitCollection.userInterfaceIdiom == .pad }

    private func isFunctionKey(_ key: Key) -> Bool {
        switch key.action {
        case .shift, .backspace, .switchPage, .nextKeyboard, .returnKey, .dismissKeyboard: true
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
    }

    private func drawKey(_ keyFrame: KeyFrame) {
        let key = keyFrame.key
        let cap = keyFrame.frame
        let function = isFunctionKey(key)
        let isShiftOn = key.action == .shift && shift != .off

        var fill = function ? functionColor : letterColor
        if highlighted == key { fill = function ? letterColor : functionColor }
        if isShiftOn { fill = .white }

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
