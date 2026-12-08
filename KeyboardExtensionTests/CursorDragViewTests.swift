import KeyboardCore
import Testing
import UIKit

/// Records what the view reports while a finger drags on space.
private final class RecordsCursor: KeyboardViewDelegate {
    var began = 0
    var sideways: [Int] = []
    var lines: [Int] = []
    func keyboardView(_ view: KeyboardView, didCommit key: Key) {}
    func keyboardView(_ view: KeyboardView, didPress key: Key) {}
    func keyboardView(_ view: KeyboardView, didCommitAlternate action: KeyAction) {}
    func keyboardViewDidBeginCursorDrag(_ view: KeyboardView) { began += 1 }
    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int) { sideways.append(offset) }
    func keyboardView(_ view: KeyboardView, didMoveCursorLines lines: Int) { self.lines.append(lines) }
    func keyboardViewDidRepeatDelete(_ view: KeyboardView) {}
    func keyboardView(_ view: KeyboardView, forwardSystemSwitchTouch event: UIEvent) {}
    func keyboardView(_ view: KeyboardView, didPickSuggestion word: String) {}
}

@MainActor
@Test func dragOnSpaceMovesTheCursorInBothDirections() throws {  // owner, 2026-12-08
    let metrics = KeyboardMetrics.standard(device: .phone, isLandscape: false)
    let view = KeyboardView(frame: CGRect(x: 0, y: 0, width: 402, height: metrics.height(rows: 5)))
    let delegate = RecordsCursor()
    view.delegate = delegate
    let engine = TypingEngine()
    view.configure(
        layout: LetterLayout.tenColumns.layout(for: .letters, options: .init(showsGlobe: false, showsDismiss: false)),
        metrics: metrics, labels: { engine.label(for: $0) }, shift: .off, returnLabel: nil, isDark: false)
    view.layoutIfNeeded()

    let start = try #require(view.center(of: .space))
    view.began(touchID: 1, at: start)
    view.apply(view.tracker.heldLongEnough(1), touchID: 1, point: start)  // the hold timer firing
    #expect(delegate.began == 1)

    let x = KeyboardView.cursorStep
    let y = KeyboardView.cursorLineStep
    view.dragCursor(to: CGPoint(x: start.x + x / 2, y: start.y - y / 2))  // under a step: nothing
    #expect(delegate.sideways.isEmpty && delegate.lines.isEmpty)
    view.dragCursor(to: CGPoint(x: start.x + 2 * x, y: start.y - 2 * y))  // diagonal: up-right
    #expect(delegate.sideways == [1, 1])
    #expect(delegate.lines == [-1, -1])
    view.dragCursor(to: CGPoint(x: start.x + 2 * x, y: start.y - y))  // back down one line
    #expect(delegate.lines == [-1, -1, 1])
    view.cancelInteraction()
}
