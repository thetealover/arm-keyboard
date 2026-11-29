@testable import KeyboardCore

/// A host text field for tests: the whole text is "before the cursor".
@MainActor
final class FakeTextProxy: TextProxy {
    var text = ""
    var capitalization: CapitalizationMode = .sentences
    var returnKind: ReturnKeyKind = .default
    var cursorMoves: [Int] = []
    /// Called after each edit, like a host that reports text changes synchronously.
    var onEdit: () -> Void = {}

    var textBeforeCursor: String? { text }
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
