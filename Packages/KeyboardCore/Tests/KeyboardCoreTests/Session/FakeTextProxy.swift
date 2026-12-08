@testable import KeyboardCore

/// A host text field for tests: `text` is before the cursor, `after` after it.
@MainActor
final class FakeTextProxy: TextProxy {
    var text = ""
    var after = ""
    var capitalization: CapitalizationMode = .sentences
    var returnKind: ReturnKeyKind = .default
    var autocorrectionDisabled = false
    var spellCheckingDisabled = false
    /// False for a host that gives no text around the cursor (some web views).
    var givesContext = true
    /// Text selected in the field, if any.
    var selected = ""
    var cursorMoves: [Int] = []
    /// Called after each edit, like a host that reports text changes synchronously.
    var onEdit: () -> Void = {}

    var textBeforeCursor: String? { givesContext ? text : nil }
    var textAfterCursor: String? { givesContext ? after : nil }
    var hasSelection: Bool { !selected.isEmpty }
    func insert(_ string: String) {
        text += string
        onEdit()
    }
    func deleteBackward() {
        if !text.isEmpty { text.removeLast() }
        onEdit()
    }
    func moveCursor(by offset: Int) { cursorMoves.append(offset) }
}
