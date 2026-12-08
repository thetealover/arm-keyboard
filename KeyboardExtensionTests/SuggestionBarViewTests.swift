import KeyboardCore
import Testing
import UIKit

/// Records what the view reports.
private final class Records: KeyboardViewDelegate {
    var picked: [String] = []
    var committed: [Key] = []
    func keyboardView(_ view: KeyboardView, didCommit key: Key) { committed.append(key) }
    func keyboardView(_ view: KeyboardView, didPress key: Key) {}
    func keyboardView(_ view: KeyboardView, didCommitAlternate action: KeyAction) {}
    func keyboardViewDidBeginCursorDrag(_ view: KeyboardView) {}
    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int) {}
    func keyboardView(_ view: KeyboardView, didMoveCursorLines lines: Int) {}
    func keyboardViewDidRepeatDelete(_ view: KeyboardView) {}
    func keyboardView(_ view: KeyboardView, forwardSystemSwitchTouch event: UIEvent) {}
    func keyboardView(_ view: KeyboardView, didPickSuggestion word: String) { picked.append(word) }
}

private let metrics = KeyboardMetrics.standard(device: .phone, isLandscape: false)

@MainActor
private func barView(_ suggestions: [String?], delegate: Records) -> KeyboardView {
    let view = KeyboardView(frame: CGRect(x: 0, y: 0, width: 402, height: metrics.height(rows: 5)))
    view.delegate = delegate
    let engine = TypingEngine()
    view.configure(
        layout: LetterLayout.tenColumns.layout(for: .letters, options: .init(showsGlobe: false, showsDismiss: false)),
        metrics: metrics, labels: { engine.label(for: $0) }, shift: .off, returnLabel: nil, isDark: false,
        suggestions: suggestions)
    view.layoutIfNeeded()
    return view
}

@MainActor
private func slotCentre(_ i: Int) -> CGPoint {
    let slot = KeyGeometry.suggestionSlots(width: 402, metrics: metrics)[i]
    return CGPoint(x: slot.midX, y: slot.midY)
}

@MainActor @Test func aTapInTheStripPicksTheWordWhenTheBarHasWords() {
    let delegate = Records()
    let view = barView([nil, "բարև", nil], delegate: delegate)
    #expect(view.began(touchID: 1, at: slotCentre(1)) == nil)
    view.ended(touchID: 1, at: slotCentre(1))
    #expect(delegate.picked == ["բարև"])
    #expect(delegate.committed.isEmpty)
}
@MainActor @Test func aTapInTheStripGoesToTheTopRowWhenTheBarIsEmpty() {
    let delegate = Records()
    let view = barView([nil, nil, nil], delegate: delegate)
    let key = view.began(touchID: 1, at: slotCentre(1))
    #expect(key != nil)
    view.ended(touchID: 1, at: slotCentre(1))
    #expect(delegate.picked.isEmpty && delegate.committed == [key].compactMap { $0 })
}
@MainActor @Test func slidingOutOfTheSlotCancelsThePick() {
    let delegate = Records()
    let view = barView(["բարի", "բարև", nil], delegate: delegate)
    view.began(touchID: 1, at: slotCentre(1))
    view.ended(touchID: 1, at: slotCentre(0))
    #expect(delegate.picked.isEmpty && delegate.committed.isEmpty)
}
@MainActor @Test func aTapOnAnEmptySlotPicksNothing() {
    let delegate = Records()
    let view = barView([nil, "բարև", nil], delegate: delegate)
    view.began(touchID: 1, at: slotCentre(0))
    view.ended(touchID: 1, at: slotCentre(0))
    #expect(delegate.picked.isEmpty && delegate.committed.isEmpty)
}
@MainActor @Test func changingSuggestionsKeepsTheCachedCaps() {
    let delegate = Records()
    let view = barView([nil, "բարև", nil], delegate: delegate)
    let caps = view.layer.contents as AnyObject?
    let engine = TypingEngine()
    view.configure(
        layout: view.layout, metrics: metrics, labels: { engine.label(for: $0) }, shift: .off, returnLabel: nil,
        isDark: false, suggestions: ["բարի", "բարձր", nil])
    #expect(view.layer.contents as AnyObject? === caps)
}
@MainActor @Test func aBarTapCommitsTheHeldKeyFirst() throws {  // final review I-4: two thumbs
    let delegate = Records()
    let view = barView([nil, "բարև", nil], delegate: delegate)
    let letter = try #require(view.frames.first { if case .letter = $0.key.action { true } else { false } })
    view.began(touchID: 1, at: CGPoint(x: letter.frame.midX, y: letter.frame.midY))
    view.began(touchID: 2, at: slotCentre(1))
    #expect(delegate.committed == [letter.key])
    view.ended(touchID: 2, at: slotCentre(1))
    view.ended(touchID: 1, at: CGPoint(x: letter.frame.midX, y: letter.frame.midY))
    #expect(delegate.committed == [letter.key] && delegate.picked == ["բարև"])
}
@MainActor @Test func aBarTapPicksTheWordShownWhenTheFingerLanded() {  // final review I-4
    let delegate = Records()
    let view = barView([nil, "բարև", nil], delegate: delegate)
    view.began(touchID: 1, at: slotCentre(1))
    let engine = TypingEngine()
    view.configure(
        layout: view.layout, metrics: metrics, labels: { engine.label(for: $0) }, shift: .off, returnLabel: nil,
        isDark: false, suggestions: [nil, "բարի", nil])
    view.ended(touchID: 1, at: slotCentre(1))
    #expect(delegate.picked == ["բարև"])
}
@MainActor @Test func aKeyPressDoesNotRedrawTheBar() throws {  // the bar has its own layer
    let delegate = Records()
    let view = barView([nil, "բարև", nil], delegate: delegate)
    view.suggestionBar.layer.displayIfNeeded()
    let letter = try #require(view.frames.first { if case .letter = $0.key.action { true } else { false } })
    view.began(touchID: 1, at: CGPoint(x: letter.frame.midX, y: letter.frame.midY))
    #expect(!view.suggestionBar.layer.needsDisplay())
    view.ended(touchID: 1, at: CGPoint(x: letter.frame.midX, y: letter.frame.midY))
    view.began(touchID: 2, at: slotCentre(1))
    #expect(view.suggestionBar.layer.needsDisplay())
    view.cancelInteraction()
}
