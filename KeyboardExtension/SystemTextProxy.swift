import KeyboardCore
import UIKit

/// Adapts the host field's `UITextDocumentProxy` to `TextProxy`. It reads the controller's proxy on each
/// call, because iOS can hand the controller a new one between fields.
final class SystemTextProxy: TextProxy {
    private weak var controller: UIInputViewController?

    init(controller: UIInputViewController) { self.controller = controller }

    private var proxy: UITextDocumentProxy? { controller?.textDocumentProxy }

    var textBeforeCursor: String? { proxy?.documentContextBeforeInput }
    var textAfterCursor: String? { proxy?.documentContextAfterInput }
    var hasSelection: Bool { !(proxy?.selectedText ?? "").isEmpty }

    var capitalization: CapitalizationMode {
        switch proxy?.autocapitalizationType {
        case .some(.none): .none
        case .some(.words): .words
        case .some(.allCharacters): .allCharacters
        case .some(.sentences), nil: .sentences
        @unknown default: .sentences
        }
    }

    var returnKind: ReturnKeyKind {
        switch proxy?.returnKeyType {
        case .search, .google, .yahoo: .search
        case .go: .go
        case .send: .send
        case .done: .done
        case .next, .continue: .next
        case .join: .join
        default: .default
        }
    }

    var autocorrectionDisabled: Bool { proxy?.autocorrectionType == .no }
    var spellCheckingDisabled: Bool { proxy?.spellCheckingType == .no }

    func insert(_ text: String) { proxy?.insertText(text) }
    func deleteBackward() { proxy?.deleteBackward() }
    func moveCursor(by offset: Int) { proxy?.adjustTextPosition(byCharacterOffset: offset) }
}
