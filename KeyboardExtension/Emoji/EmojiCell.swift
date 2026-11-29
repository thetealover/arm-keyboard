import UIKit

final class EmojiCell: UICollectionViewCell {
    static let id = "emoji"
    let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = .systemFont(ofSize: KeyboardStyle.emojiFontSize)
        label.textAlignment = .center
        contentView.addSubview(label)
        selectedBackgroundView = nil
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = contentView.bounds
    }

    override var isHighlighted: Bool {
        didSet {
            contentView.backgroundColor = isHighlighted ? UIColor.label.withAlphaComponent(0.12) : .clear
            contentView.layer.cornerRadius = KeyboardStyle.overlayCornerRadius
        }
    }
}
