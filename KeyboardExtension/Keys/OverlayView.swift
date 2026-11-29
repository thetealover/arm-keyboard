import UIKit

/// Transparent layer above the cached key caps; draws only touch-dependent content.
final class OverlayView: UIView {
    weak var owner: KeyboardView?
    override func draw(_ rect: CGRect) { owner?.drawOverlay() }
}
