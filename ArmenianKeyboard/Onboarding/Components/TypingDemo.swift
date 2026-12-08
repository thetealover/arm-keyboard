import KeyboardCore
import SwiftUI

/// The keyboard preview typing «Բարև» key by key, on a loop; still when Reduce Motion is on.
/// Decorative: hidden from VoiceOver.
struct TypingDemo: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppSettings.self) private var settings
    private static let step = 0.6
    /// The key pressed at each step. The 10-column layout has no և key (it is held on ե), so ե lights up there.
    private var keys: [String?] {
        let page = settings.letterLayout.layout(for: .letters, options: .init(showsGlobe: false, showsDismiss: false))
        let ev = page.rows.flatMap(\.keys).contains { $0.id == "letter.և" } ? "letter.և" : "letter.ե"
        return ["letter.բ", "letter.ա", "letter.ր", ev, nil, nil]
    }
    private let typed = ["Բ", "Բա", "Բար", "Բարև", "Բարև", ""]

    var body: some View {
        let keys = self.keys
        TimelineView(.periodic(from: .now, by: Self.step)) { context in
            let i = reduceMotion ? 3 : Int(context.date.timeIntervalSinceReferenceDate / Self.step) % keys.count
            VStack(spacing: 12) {
                Text(verbatim: typed[i].isEmpty ? " " : typed[i])
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .padding(.vertical, 4)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                LayoutPreview(layout: settings.letterLayout, highlighted: keys[i])
            }
        }
        .accessibilityHidden(true)
    }
}
