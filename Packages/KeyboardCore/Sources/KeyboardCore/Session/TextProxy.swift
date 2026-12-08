/// The host app's text field, as the keyboard sees it. The extension adapts iOS's `UITextDocumentProxy`;
/// tests use a fake. Main-actor isolated because iOS only lets the keyboard touch the field from the main thread.
@MainActor
public protocol TextProxy: AnyObject {
    /// Text before the cursor; nil when the host gives none (secure fields, some web views).
    var textBeforeCursor: String? { get }
    /// Text after the cursor; nil when the host gives none.
    var textAfterCursor: String? { get }
    /// Text is selected: a tap on a suggestion would delete the selection, so the bar stays empty.
    var hasSelection: Bool { get }
    var capitalization: CapitalizationMode { get }
    var returnKind: ReturnKeyKind { get }
    /// The field asks for no autocorrection (`autocorrectionType == .no`): no suggestions, no learning.
    var autocorrectionDisabled: Bool { get }
    /// The field asks for no spell checking (`spellCheckingType == .no`): no learning.
    var spellCheckingDisabled: Bool { get }
    func insert(_ text: String)
    func deleteBackward()
    func moveCursor(by offset: Int)
}

/// What only the keyboard's view controller can do.
public enum SystemRequest: Equatable, Sendable { case advanceToNextKeyboard, dismissKeyboard }
