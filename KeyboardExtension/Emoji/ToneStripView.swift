import KeyboardCore
import UIKit

/// The six forms of one emoji (default + five tones) above the pressed emoji; sliding selects one.
final class ToneStripView: UIView {
    private var emoji: Emoji?
    private var cells: [CGRect] = []
    private var labels: [UILabel] = []
    private var selectedIndex: Int?

    var selection: (Emoji, SkinTone)? {
        guard let emoji, let selectedIndex, let tone = SkinTone(rawValue: selectedIndex) else { return nil }
        return (emoji, tone)
    }

    func show(emoji: Emoji, cells: [CGRect]) {
        guard let superview, let first = cells.first else { return }
        self.emoji = emoji
        self.cells = cells
        selectedIndex = nil
        frame = cells.reduce(first) { $0.union($1) }
        backgroundColor = .secondarySystemBackground
        layer.cornerRadius = KeyboardStyle.overlayCornerRadius
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 3
        layer.shadowOffset = CGSize(width: 0, height: 1)
        for label in labels { label.removeFromSuperview() }
        labels = SkinTone.allCases.enumerated().map { index, tone in
            let label = UILabel()
            label.text = emoji.text(in: tone)
            label.font = .systemFont(ofSize: KeyboardStyle.toneStripFontSize)
            label.textAlignment = .center
            label.frame = superview.convert(cells[index], to: self)
            label.layer.cornerRadius = KeyboardStyle.menuSelectionCornerRadius
            label.clipsToBounds = true
            addSubview(label)
            return label
        }
        isHidden = false
        superview.bringSubviewToFront(self)
    }

    /// Selects the form nearest the finger while it is over the strip (or within 12 pt of it).
    func select(at point: CGPoint) {
        guard !isHidden, frame.insetBy(dx: 0, dy: -12).contains(point) else {
            setSelected(nil)
            return
        }
        func distance(_ r: CGRect) -> CGFloat {
            let dx = max(r.minX - point.x, 0, point.x - r.maxX)
            let dy = max(r.minY - point.y, 0, point.y - r.maxY)
            return dx * dx + dy * dy
        }
        setSelected(cells.indices.min { distance(cells[$0]) < distance(cells[$1]) })
    }

    private func setSelected(_ index: Int?) {
        selectedIndex = index
        for (i, label) in labels.enumerated() { label.backgroundColor = i == index ? .systemBlue : .clear }
    }

    func hide() {
        isHidden = true
        emoji = nil
        selectedIndex = nil
    }
}
