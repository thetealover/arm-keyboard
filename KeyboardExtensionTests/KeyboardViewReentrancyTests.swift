import KeyboardCore
import Testing
import UIKit

/// Stands in for the controller, which tears the view's interaction down when a commit switches pages
/// (the smiley key opening the emoji page).
private final class TearsDownOnCommit: KeyboardViewDelegate {
    weak var view: KeyboardView?
    func keyboardView(_ view: KeyboardView, didCommit key: Key) { view.cancelInteraction() }
    func keyboardView(_ view: KeyboardView, didPress key: Key) {}
    func keyboardView(_ view: KeyboardView, didCommitAlternate action: KeyAction) {}
    func keyboardViewDidBeginCursorDrag(_ view: KeyboardView) {}
    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int) {}
    func keyboardView(_ view: KeyboardView, didMoveCursorLines lines: Int) {}
    func keyboardViewDidRepeatDelete(_ view: KeyboardView) {}
    func keyboardView(_ view: KeyboardView, forwardSystemSwitchTouch event: UIEvent) {}
    func keyboardView(_ view: KeyboardView, didPickSuggestion word: String) {}
}

@MainActor
@Test func rolloverThatSwitchesPagesLeavesNoDeleteRepeating() throws {  // final review C-1
    let metrics = KeyboardMetrics.standard(device: .phone, isLandscape: false)
    let view = KeyboardView(frame: CGRect(x: 0, y: 0, width: 402, height: metrics.height(rows: 5)))
    let delegate = TearsDownOnCommit()
    view.delegate = delegate
    let engine = TypingEngine()
    view.configure(
        layout: LetterLayout.tenColumns.layout(for: .letters, options: .init(showsGlobe: false, showsDismiss: false)),
        metrics: metrics, labels: { engine.label(for: $0) }, shift: .off, returnLabel: nil, isDark: false)
    view.layoutIfNeeded()

    view.began(touchID: 1, at: try #require(view.center(of: .emojiKeyboard)))  // finger 1 on the smiley
    view.began(touchID: 2, at: try #require(view.center(of: .backspace)))  // finger 2 lands on delete
    #expect(!view.isRepeatingDelete)
    view.cancelInteraction()
}
