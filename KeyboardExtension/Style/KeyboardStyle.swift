import UIKit

/// Colours, fonts and corner radii of the keyboard, close to the system keyboard's.
struct KeyboardStyle {
    let isDark: Bool
    let isPad: Bool

    var letterKey: UIColor { isDark ? UIColor(white: 0.42, alpha: 1) : .white }
    var functionKey: UIColor {
        isDark ? UIColor(white: 0.27, alpha: 1) : UIColor(red: 0.68, green: 0.71, blue: 0.75, alpha: 1)
    }
    var shadow: UIColor { UIColor(white: 0, alpha: isDark ? 0.5 : 0.3) }
    var text: UIColor { isDark ? .white : .black }
    var hintText: UIColor { text.withAlphaComponent(0.6) }

    var letterFontSize: CGFloat { isPad ? 26 : 22 }
    static let functionFontSize: CGFloat = 16
    static let hintFontSize: CGFloat = 10
    static let popupFontSize: CGFloat = 30
    static let symbolPointSize: CGFloat = 18
    static let emojiFontSize: CGFloat = 30
    static let toneStripFontSize: CGFloat = 28
    static let barSymbolPointSize: CGFloat = 16

    static let keyCornerRadius: CGFloat = 5
    static let overlayCornerRadius: CGFloat = 8
    static let menuSelectionCornerRadius: CGFloat = 6
}
