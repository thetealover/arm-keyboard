import KeyboardCore
import UIKit

/// The emoji page's bottom row: ABC, the globe when the system requires it, one symbol per category, delete,
/// and dismiss on iPad. It reports taps through closures; the emoji view decides what they do.
final class EmojiBottomBar: UIStackView {
    var onPress: () -> Void = {}
    var onABC: () -> Void = {}
    var onGlobe: (UIEvent) -> Void = { _ in }
    var onCategory: (EmojiCategory) -> Void = { _ in }
    var onDeleteDown: () -> Void = {}
    var onDeleteUp: () -> Void = {}
    var onDismiss: () -> Void = {}

    private var categoryButtons: [EmojiCategory: UIButton] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .horizontal
        distribution = .fill
        alignment = .fill
    }
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func rebuild(categories: [EmojiCategory], showsGlobe: Bool, showsDismiss: Bool) {
        for view in arrangedSubviews { view.removeFromSuperview() }
        categoryButtons = [:]

        let abc = UIButton(type: .system)
        abc.setTitle("ԱԲԳ", for: .normal)
        abc.titleLabel?.font = .systemFont(ofSize: KeyboardStyle.functionFontSize)
        abc.tintColor = .label
        abc.addTarget(self, action: #selector(tapABC), for: .touchUpInside)
        abc.addTarget(self, action: #selector(pressed), for: .touchDown)
        abc.widthAnchor.constraint(equalToConstant: 52).isActive = true
        addArrangedSubview(abc)

        if showsGlobe {
            let globe = symbolButton("globe")
            globe.addTarget(self, action: #selector(globeTouch(_:event:)), for: .allTouchEvents)
            globe.widthAnchor.constraint(equalToConstant: 40).isActive = true
            addArrangedSubview(globe)
        }

        let symbols = UIStackView()
        symbols.axis = .horizontal
        symbols.distribution = .fillEqually
        for category in categories {
            let button = symbolButton(category.symbolName)
            button.tag = category.rawValue
            button.addTarget(self, action: #selector(tapCategory(_:)), for: .touchUpInside)
            symbols.addArrangedSubview(button)
            categoryButtons[category] = button
        }
        addArrangedSubview(symbols)

        let delete = symbolButton("delete.left")
        delete.addTarget(self, action: #selector(deleteDown), for: .touchDown)
        delete.addTarget(self, action: #selector(deleteUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        delete.widthAnchor.constraint(equalToConstant: 52).isActive = true
        addArrangedSubview(delete)

        if showsDismiss {
            let dismiss = symbolButton("keyboard.chevron.compact.down")
            dismiss.addTarget(self, action: #selector(tapDismiss), for: .touchUpInside)
            dismiss.widthAnchor.constraint(equalToConstant: 40).isActive = true
            addArrangedSubview(dismiss)
        }
    }

    private func symbolButton(_ name: String) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(
            UIImage(
                systemName: name,
                withConfiguration: UIImage.SymbolConfiguration(pointSize: KeyboardStyle.barSymbolPointSize)),
            for: .normal)
        button.tintColor = .secondaryLabel
        return button
    }

    /// Tints the current category's symbol.
    func highlight(_ category: EmojiCategory) {
        for (c, button) in categoryButtons { button.tintColor = c == category ? .label : .secondaryLabel }
    }

    @objc private func pressed() { onPress() }
    @objc private func tapABC() { onABC() }
    @objc private func tapDismiss() { onDismiss() }
    @objc private func globeTouch(_ sender: UIButton, event: UIEvent) { onGlobe(event) }
    @objc private func tapCategory(_ sender: UIButton) { EmojiCategory(rawValue: sender.tag).map(onCategory) }
    @objc private func deleteDown() { onDeleteDown() }
    @objc private func deleteUp() { onDeleteUp() }
}
