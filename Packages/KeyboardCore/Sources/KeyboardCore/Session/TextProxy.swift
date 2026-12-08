/// The host app's text field, as the keyboard sees it. The extension adapts iOS's `UITextDocumentProxy`;
/// tests use a fake. Main-actor isolated because iOS only lets the keyboard touch the field from the main thread.
@MainActor
public protocol TextProxy: AnyObject {
    /// Text before the cursor; nil when the host gives none (secure fields, some web views).
    var textBeforeCursor: String? { get }
    /// Text after the cursor; nil when the host gives none.
    var textAfterCursor: String? { get }
    var capitalization: CapitalizationMode { get }
    var returnKind: ReturnKeyKind { get }
    func insert(_ text: String)
    func deleteBackward()
    func moveCursor(by offset: Int)
}

/// What only the keyboard's view controller can do.
public enum SystemRequest: Equatable, Sendable { case advanceToNextKeyboard, dismissKeyboard }
