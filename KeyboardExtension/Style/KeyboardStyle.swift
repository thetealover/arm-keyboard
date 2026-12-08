import UIKit

/// Colours, fonts and corner radii of the keyboard, close to the system keyboard's.
struct KeyboardStyle {
    let isDark: Bool
    let isPad: Bool

    /// Dark: Apple's iOS 26 keyboard draws every key, letter or function, in one grey with no shadow
    /// (sampled from the owner's screenshot, 2026-12-08). Light keeps the earlier colours.
    var letterKey: UIColor { isDark ? UIColor(white: 68 / 255, alpha: 1) : .white }
    var functionKey: UIColor {
        isDark ? UIColor(white: 68 / 255, alpha: 1) : UIColor(red: 0.68, green: 0.71, blue: 0.75, alpha: 1)
    }
    /// A pressed key: lighter in dark, the other key colour in light.
    private func pressedKey(function: Bool) -> UIColor {
        if isDark { return UIColor(white: 107 / 255, alpha: 1) }
        return function ? letterKey : functionKey
    }
    func keyFill(function: Bool, pressed: Bool, shiftOn: Bool) -> UIColor {
        if shiftOn { return isDark ? functionKey : .white }  // dark: Apple fills the arrow, not the key
        if pressed { return pressedKey(function: function) }
        return function ? functionKey : letterKey
    }
    var shiftOnGlyph: UIColor { isDark ? .white : .black }
    var shadow: UIColor { UIColor(white: 0, alpha: isDark ? 0 : 0.3) }
    var text: UIColor { isDark ? .white : .black }
    var hintText: UIColor { text.withAlphaComponent(0.6) }
    /// Between neighbouring words in the suggestion bar.
    var separator: UIColor { text.withAlphaComponent(0.25) }
    /// Behind a suggestion while a finger is on it.
    var suggestionPressed: UIColor { isDark ? UIColor(white: 1, alpha: 0.15) : UIColor(white: 0, alpha: 0.1) }

    var letterFontSize: CGFloat { isPad ? 26 : 22 }
    static let functionFontSize: CGFloat = 16
    static let suggestionFontSize: CGFloat = 16
    static let hintFontSize: CGFloat = 10
    static let popupFontSize: CGFloat = 30
    static let symbolPointSize: CGFloat = 18
    static let emojiFontSize: CGFloat = 30
    static let toneStripFontSize: CGFloat = 28
    static let barSymbolPointSize: CGFloat = 16

    static let keyCornerRadius: CGFloat = 8.5  // Apple's iOS 26 keys
    static let overlayCornerRadius: CGFloat = 8
    static let menuSelectionCornerRadius: CGFloat = 6
}
