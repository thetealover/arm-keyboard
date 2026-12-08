import KeyboardCore
import UIKit

/// Drawing of key caps, the pop-up and long-press menus. Colours and sizes come from `KeyboardStyle`.
extension KeyboardView {
    var style: KeyboardStyle { KeyboardStyle(isDark: isDark, isPad: isPad) }

    func isFunctionKey(_ key: Key) -> Bool {
        switch key.action {
        case .shift, .backspace, .switchPage, .nextKeyboard, .emojiKeyboard, .returnKey, .dismissKeyboard: true
        case .letter, .symbol, .space: false
        }
    }

    /// Called by the overlay: only what changes with touches.
    func drawOverlay() {
        drawSuggestions()  // first, so pop-ups and menus draw over the bar
        if let key = highlighted, let keyFrame = frames.first(where: { $0.key == key }) {
            drawKey(keyFrame, pressed: true)
        }
        if cursorDragTouchID != nil, let space = frames.first(where: { $0.key.action == .space }) {
            drawKey(space, pressed: true)  // dimmed while dragging the cursor
        }
        drawPopup()
        drawAlternates()
    }

    /// Enlarged preview of the pressed key, or of what a hold just typed. Letter previews are phone only;
    /// none for function keys, space or while a menu is open. Placed so the finger does not cover it.
    func drawPopup() {
        guard alternates == nil, let key = highlighted, !isFunctionKey(key), key.action != .space,
            !isPad || heldOutput != nil,
            let keyFrame = frames.first(where: { $0.key == key }),
            let text = heldOutput.map({ labels(Key(id: "held", action: $0)) }) ?? labels(key)
        else { return }
        let cap = keyFrame.frame
        let rect = KeyGeometry.popupFrame(
            size: CGSize(width: cap.width * 1.3, height: cap.height * 1.5),
            for: cap, in: bounds)
        style.shadow.setFill()
        UIBezierPath(roundedRect: rect.offsetBy(dx: 0, dy: 1), cornerRadius: KeyboardStyle.overlayCornerRadius).fill()
        style.letterKey.setFill()
        UIBezierPath(roundedRect: rect, cornerRadius: KeyboardStyle.overlayCornerRadius).fill()
        drawText(text, in: rect, size: min(KeyboardStyle.popupFontSize, rect.height * 0.7), color: style.text)
    }

    /// The bar's words, a separator between neighbouring words, and the pressed slot.
    func drawSuggestions() {
        guard barHasWords else { return }
        let slots = suggestionSlots
        for (index, slot) in slots.enumerated() {
            guard let word = suggestions[index] else { continue }
            if let touch = suggestionTouch, touch.slot == index, touch.inside {
                style.suggestionPressed.setFill()
                UIBezierPath(roundedRect: slot.insetBy(dx: 3, dy: 2), cornerRadius: KeyboardStyle.overlayCornerRadius)
                    .fill()
            }
            drawSuggestion(word, in: slot.insetBy(dx: 6, dy: 0))
            if index > 0, suggestions[index - 1] != nil {
                style.separator.setFill()
                UIRectFill(CGRect(x: slot.minX - 0.5, y: slot.midY - 9, width: 1, height: 18))
            }
        }
    }

    /// Centred; a word too wide shrinks to 75 %, then is cut in the middle.
    private func drawSuggestion(_ word: String, in rect: CGRect) {
        let base = KeyboardStyle.suggestionFontSize
        let width = (word as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: base)]).width
        let size = width > rect.width ? max(base * 0.75, base * rect.width / width) : base
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingMiddle
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: size), .foregroundColor: style.text, .paragraphStyle: paragraph,
        ]
        let height = UIFont.systemFont(ofSize: size).lineHeight
        (word as NSString).draw(
            in: CGRect(x: rect.minX, y: rect.midY - height / 2, width: rect.width, height: height),
            withAttributes: attributes)
    }

    func drawAlternates() {
        guard let menu = alternates, let first = menu.cells.first else { return }
        let strip = menu.cells.reduce(first) { $0.union($1) }
        style.shadow.setFill()
        UIBezierPath(roundedRect: strip.offsetBy(dx: 0, dy: 1), cornerRadius: KeyboardStyle.overlayCornerRadius).fill()
        style.letterKey.setFill()
        UIBezierPath(roundedRect: strip, cornerRadius: KeyboardStyle.overlayCornerRadius).fill()
        for (index, cell) in menu.cells.enumerated() {
            let selected = menu.selection == index
            if selected {
                UIColor.systemBlue.setFill()
                UIBezierPath(
                    roundedRect: cell.insetBy(dx: 3, dy: 3), cornerRadius: KeyboardStyle.menuSelectionCornerRadius
                ).fill()
            }
            let probe = Key(id: "alternate.\(index)", action: menu.items[index])
            drawText(
                labels(probe) ?? "", in: cell, size: min(style.letterFontSize, cell.height * 0.7),
                color: selected ? .white : style.text)
        }
    }

    /// `pressed` draws the key in its touched state (or, for space, dimmed during a cursor drag).
    func drawKey(_ keyFrame: KeyFrame, pressed: Bool) {
        let key = keyFrame.key
        let cap = keyFrame.frame
        let function = isFunctionKey(key)
        let isShiftOn = key.action == .shift && shift != .off

        let fill = style.keyFill(function: function, pressed: pressed, shiftOn: isShiftOn)

        style.shadow.setFill()
        UIBezierPath(roundedRect: cap.offsetBy(dx: 0, dy: 1), cornerRadius: KeyboardStyle.keyCornerRadius).fill()
        fill.setFill()
        UIBezierPath(roundedRect: cap, cornerRadius: KeyboardStyle.keyCornerRadius).fill()

        let color: UIColor = isShiftOn ? style.shiftOnGlyph : style.text
        if let symbol = symbolName(for: key), key.action != .returnKey || returnLabel == nil {
            drawSymbol(symbol, in: cap, color: color)
        } else if key.action == .space, let text = labels(key) {
            drawText(text, in: cap, size: KeyboardStyle.functionFontSize, color: style.hintText)  // «Հայերեն»
        } else if let text = (key.action == .returnKey ? returnLabel : labels(key)) {
            // Keys with a corner hint draw their letter 2 pt lower so the two never touch.
            drawText(
                text, in: key.hint == nil ? cap : cap.offsetBy(dx: 0, dy: 2),
                size: function ? KeyboardStyle.functionFontSize : style.letterFontSize, color: color)
        }
        if let hint = key.hint { drawHint(hint, in: cap) }
    }

    func symbolName(for key: Key) -> String? {
        switch key.action {
        case .shift:
            switch shift {
            case .off: "shift"
            case .on: "shift.fill"
            case .locked: "capslock.fill"
            }
        case .backspace: "delete.left"
        case .nextKeyboard: "globe"
        case .emojiKeyboard: "face.smiling"
        case .returnKey: "return"
        case .dismissKeyboard: "keyboard.chevron.compact.down"
        default: nil
        }
    }

    func drawSymbol(_ name: String, in rect: CGRect, color: UIColor) {
        let config = UIImage.SymbolConfiguration(pointSize: KeyboardStyle.symbolPointSize, weight: .regular)
        guard
            let image = UIImage(systemName: name, withConfiguration: config)?
                .withTintColor(color, renderingMode: .alwaysOriginal)
        else { return }
        let size = image.size
        image.draw(
            in: CGRect(
                x: rect.midX - size.width / 2, y: rect.midY - size.height / 2,
                width: size.width, height: size.height))
    }

    /// Small secondary text in the cap's top-right corner, e.g. the digit a hold types.
    func drawHint(_ hint: String, in cap: CGRect) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: KeyboardStyle.hintFontSize),
            .foregroundColor: style.hintText,
        ]
        let size = (hint as NSString).size(withAttributes: attributes)
        (hint as NSString).draw(at: CGPoint(x: cap.maxX - size.width - 3, y: cap.minY + 1), withAttributes: attributes)
    }

    /// Centred text, shrunk if needed so it keeps 3 pt clear of the rect's sides (e.g. shifted "Եվ").
    func drawText(_ text: String, in rect: CGRect, size: CGFloat, color: UIColor) {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: size), .foregroundColor: color,
        ]
        var textSize = (text as NSString).size(withAttributes: attributes)
        let available = rect.width - 6
        if textSize.width > available, available > 0 {
            attributes[.font] = UIFont.systemFont(ofSize: size * available / textSize.width)
            textSize = (text as NSString).size(withAttributes: attributes)
        }
        (text as NSString).draw(
            at: CGPoint(x: rect.midX - textSize.width / 2, y: rect.midY - textSize.height / 2),
            withAttributes: attributes)
    }
}
