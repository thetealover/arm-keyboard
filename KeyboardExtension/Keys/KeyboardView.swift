import KeyboardCore
import UIKit

@MainActor
protocol KeyboardViewDelegate: AnyObject {
    func keyboardView(_ view: KeyboardView, didCommit key: Key)
    func keyboardView(_ view: KeyboardView, didPress key: Key)  // touch-down, for feedback
    func keyboardView(_ view: KeyboardView, didCommitAlternate action: KeyAction)
    func keyboardViewDidBeginCursorDrag(_ view: KeyboardView)
    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int)  // one step sideways, ±1
    func keyboardView(_ view: KeyboardView, didMoveCursorLines lines: Int)  // one line up (-1) or down (+1)
    func keyboardViewDidRepeatDelete(_ view: KeyboardView)
    /// Touches on the globe and emoji keys go to the system's input-mode handling.
    func keyboardView(_ view: KeyboardView, forwardSystemSwitchTouch event: UIEvent)
    /// A tap on a word in the suggestion bar.
    func keyboardView(_ view: KeyboardView, didPickSuggestion word: String)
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

    var layout = PageLayout(columns: 10, rows: [])
    var metrics = KeyboardMetrics.standard(device: .phone, isLandscape: false)
    var labels: (Key) -> String? = { _ in nil }
    var shift: ShiftState = .off
    var returnLabel: String?
    var isDark = false
    /// The suggestion bar's words in slot order (see `SuggestionBar.slots`); nil where a slot is empty.
    var suggestions: [String?] = [nil, nil, nil]
    /// The appearance the bar was last drawn for; a change redraws it.
    var barDrawnDark = false

    var frames: [KeyFrame] = []
    var highlighted: Key?
    var tracker = TouchTracker()
    var touchIDs: [UITouch: Int] = [:]
    var nextTouchID = 0
    var lastBoundsSize: CGSize = .zero

    // Long press, delete repeat, cursor drag, alternates menu
    static let holdDelay: TimeInterval = 0.4
    static let cursorStep: CGFloat = 9
    static let cursorLineStep: CGFloat = 20  // vertical drag per line
    var holdTimers: [Int: Timer] = [:]
    var deleteTimer: Timer?
    var deleteTouchID: Int?
    var deleteStart: CFTimeInterval = 0
    var cursorDragTouchID: Int?
    var cursorAnchor: CGPoint = .zero
    var alternatesTouchID: Int?
    var alternates: (items: [KeyAction], cells: [CGRect], selection: Int?)?
    /// What a hold just typed; the pop-up shows it until the highlight clears.
    var heldOutput: KeyAction?
    var systemSwitchTouches: Set<UITouch> = []
    /// A touch that began in the suggestion bar: its slot, the word shown there when the finger landed, and
    /// whether the finger is still inside that slot.
    var suggestionTouch: (id: Int, slot: Int, word: String?, inside: Bool)?

    /// Bumped by `cancelInteraction()`. Touch handling compares it across delegate calls, because a delegate
    /// (the controller switching pages on a rollover commit) can cancel everything re-entrantly mid-touch.
    var interactionGeneration = 0

    let suggestionBar = SuggestionBarView()
    let overlay = OverlayView()
    /// Everything the cached key caps depend on; the caps are re-rendered only when this changes.
    struct CapsState: Equatable {
        var size: CGSize, scale: CGFloat, isPad: Bool, isDark: Bool
        var layout: PageLayout, shift: ShiftState, returnLabel: String?, labels: [String?]
    }
    var renderedCaps: CapsState?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isOpaque = false
        backgroundColor = .clear
        for layer in [suggestionBar, overlay] as [UIView] {
            layer.isUserInteractionEnabled = false
            layer.isOpaque = false
            layer.backgroundColor = .clear
            layer.contentMode = .redraw
            addSubview(layer)  // the bar below the overlay, so pop-ups draw over it
        }
        suggestionBar.owner = self
        overlay.owner = self
        // Display scale or idiom changes invalidate the cached caps.
        registerForTraitChanges([UITraitDisplayScale.self, UITraitUserInterfaceIdiom.self]) { (self: Self, _) in
            self.renderCapsIfNeeded()
        }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(
        layout: PageLayout, metrics: KeyboardMetrics, labels: @escaping (Key) -> String?,
        shift: ShiftState, returnLabel: String?, isDark: Bool, suggestions: [String?] = [nil, nil, nil]
    ) {
        self.layout = layout
        self.metrics = metrics
        self.labels = labels
        self.shift = shift
        self.returnLabel = returnLabel
        self.isDark = isDark
        if self.suggestions != suggestions || isDark != barDrawnDark {
            self.suggestions = suggestions  // drawn on its own layer: the cached caps don't depend on it
            barDrawnDark = isDark
            suggestionBar.setNeedsDisplay()
        }
        recomputeFrames()
        renderCapsIfNeeded()
        overlay.setNeedsDisplay()
    }

    // MARK: Geometry

    var suggestionSlots: [CGRect] { KeyGeometry.suggestionSlots(width: bounds.width, metrics: metrics) }

    /// While the bar shows a word, touches that begin in the strip are the bar's; otherwise the top row's.
    var barHasWords: Bool { suggestions.contains { $0 != nil } }

    /// The row pitch follows the view height so pages with fewer rows (numbers, symbols) fill the same height.
    func recomputeFrames() {
        var m = metrics
        let available = bounds.height - m.topMargin - m.bottomMargin
        if available > 0, !layout.rows.isEmpty { m.rowPitch = available / CGFloat(layout.rows.count) }
        frames = KeyGeometry.frames(
            for: layout, in: bounds.size, metrics: m,
            maxKeyHeight: metrics.rowPitch - metrics.gap)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastBoundsSize {
            lastBoundsSize = bounds.size
            cancelInteraction()
        }
        suggestionBar.frame = bounds
        overlay.frame = bounds
        recomputeFrames()
        renderCapsIfNeeded()
        overlay.setNeedsDisplay()
    }

    func renderCapsIfNeeded() {
        let scale = traitCollection.displayScale > 0 ? traitCollection.displayScale : 2
        let state = CapsState(
            size: bounds.size, scale: scale, isPad: isPad, isDark: isDark, layout: layout,
            shift: shift, returnLabel: returnLabel, labels: frames.map { labels($0.key) })
        guard state != renderedCaps else { return }
        renderedCaps = state
        guard bounds.width > 0, bounds.height > 0 else {
            layer.contents = nil
            return
        }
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
        if suggestionTouch != nil {
            suggestionTouch = nil
            suggestionBar.setNeedsDisplay()
        }
        stopAllTimers()
    }

    func stopAllTimers() {
        for timer in holdTimers.values { timer.invalidate() }
        holdTimers.removeAll()
        deleteTimer?.invalidate()
        deleteTimer = nil
        deleteTouchID = nil
    }

    var isPad: Bool { traitCollection.userInterfaceIdiom == .pad }
}
