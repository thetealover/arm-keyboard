public enum ReturnKeyKind: Sendable { case `default`, search, go, send, done, next, join }

public enum ReturnKeyLabel {
    /// Armenian label for the return key; nil means draw the return symbol.
    public static func text(for kind: ReturnKeyKind) -> String? {
        switch kind {
        case .default: nil
        case .search: "Որոնել"
        case .go: "Գնալ"
        case .send: "Ուղարկել"
        case .done: "Պատրաստ"
        case .next: "Հաջորդ"
        case .join: "Միանալ"
        }
    }
}
