import KeyboardCore
import SwiftUI

/// The letters page drawn from the same layout data and geometry the keyboard uses (no image asset).
struct LayoutPreview: View {
    /// The letters layout to draw.
    let layout: LetterLayout
    private let metrics = KeyboardMetrics.standard(device: .phone, isLandscape: false)
    private let engine = TypingEngine()
    /// Key ID drawn as pressed, in the accent colour (the typing demo).
    var highlighted: String? = nil

    private static func symbol(for action: KeyAction) -> String? {
        switch action {
        case .shift: "shift"
        case .backspace: "delete.left"
        case .emojiKeyboard: "face.smiling"
        case .returnKey: "return"
        default: nil
        }
    }

    var body: some View {
        let page = layout.layout(for: .letters, options: .init(showsGlobe: false, showsDismiss: false))
        let reference = CGSize(width: 393, height: metrics.height(rows: 5) - metrics.topMargin + 8)
        Canvas { context, size in
            let scale = size.width / reference.width
            var m = metrics
            m.topMargin = 8
            for keyFrame in KeyGeometry.frames(for: page, in: reference, metrics: m) {
                let rect = keyFrame.frame.applying(CGAffineTransform(scaleX: scale, y: scale))
                let pressed = keyFrame.key.id == highlighted
                context.fill(
                    Path(roundedRect: rect, cornerRadius: 5 * scale),
                    with: .color(pressed ? Color.accentColor : Color(.secondarySystemBackground)))
                let center = CGPoint(x: rect.midX, y: rect.midY)
                if let label = engine.label(for: keyFrame.key) {
                    context.draw(
                        Text(label).font(.system(size: 18 * scale)).foregroundStyle(pressed ? .white : .primary),
                        at: center)
                } else if let symbol = Self.symbol(for: keyFrame.key.action) {
                    context.draw(Text(Image(systemName: symbol)).font(.system(size: 15 * scale)), at: center)
                }
            }
        }
        .aspectRatio(reference.width / reference.height, contentMode: .fit)
        .padding(8)
        .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityHidden(true)
    }
}
