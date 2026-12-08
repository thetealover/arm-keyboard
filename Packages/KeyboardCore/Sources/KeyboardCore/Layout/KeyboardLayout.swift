/// One letters layout, with its 123 page (the shared one unless the layout has its own). The #+= page is shared
/// by every layout (owner, 2026-12-08).
public protocol KeyboardLayout: Sendable {
    func lettersPage(_ options: LayoutOptions) -> PageLayout
    func numbersPage(_ options: LayoutOptions) -> PageLayout
}

extension KeyboardLayout {
    public func numbersPage(_ options: LayoutOptions) -> PageLayout { SharedPages.numbersPage(options) }

    public func layout(for page: Page, options: LayoutOptions) -> PageLayout {
        switch page {
        case .letters: lettersPage(options)
        case .numbers: numbersPage(options)
        case .symbols: SharedPages.symbolsPage(options)
        }
    }
}

/// The letters layout the user picks in the app; stored by its raw value in `SharedSettings`.
public enum LetterLayout: String, CaseIterable, Sendable {
    case tenColumns, elevenColumns

    public var keyboardLayout: any KeyboardLayout {
        switch self {
        case .tenColumns: TenColumnLayout()
        case .elevenColumns: ElevenColumnLayout()
        }
    }

    public func layout(for page: Page, options: LayoutOptions) -> PageLayout {
        keyboardLayout.layout(for: page, options: options)
    }
}
