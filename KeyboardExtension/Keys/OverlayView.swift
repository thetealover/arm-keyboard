import UIKit

/// Transparent layer above the cached key caps; draws only touch-dependent content.
final class OverlayView: UIView {
    weak var owner: KeyboardView?
    override func draw(_ rect: CGRect) { owner?.drawOverlay() }
}

/// Transparent layer between the cached key caps and the overlay; draws only the suggestion bar, so key presses
/// don't redraw it and pop-ups still draw over it.
final class SuggestionBarView: UIView {
    weak var owner: KeyboardView?
    override func draw(_ rect: CGRect) { owner?.drawSuggestions() }
}
