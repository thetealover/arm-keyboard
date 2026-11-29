@testable import KeyboardCore

/// A host text field for tests: the whole text is "before the cursor".
@MainActor
final class FakeTextProxy: TextProxy {
    var text = ""
    var capitalization: CapitalizationMode = .sentences
    var returnKind: ReturnKeyKind = .default
    var cursorMoves: [Int] = []

    var textBeforeCursor: String? { text }
    func insert(_ string: String) { text += string }
    func deleteBackward() { if !text.isEmpty { text.removeLast() } }
    func moveCursor(by offset: Int) { cursorMoves.append(offset) }
}
