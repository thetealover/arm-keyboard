/// One letters layout. The 123 and #+= pages are shared by every layout (owner, 2026-12-08).
public protocol KeyboardLayout: Sendable {
    func lettersPage(_ options: LayoutOptions) -> PageLayout
}

extension KeyboardLayout {
    public func layout(for page: Page, options: LayoutOptions) -> PageLayout {
        switch page {
        case .letters: lettersPage(options)
        case .numbers: SharedPages.numbersPage(options)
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
