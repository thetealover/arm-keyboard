import SwiftUI

/// The keyboard preview typing «Բարև» key by key, on a loop; still when Reduce Motion is on.
/// Decorative: hidden from VoiceOver.
struct TypingDemo: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let step = 0.6
    private let keys = ["letter.բ", "letter.ա", "letter.ր", "letter.և", nil, nil]
    private let typed = ["Բ", "Բա", "Բար", "Բարև", "Բարև", ""]

    var body: some View {
        TimelineView(.periodic(from: .now, by: Self.step)) { context in
            let i = reduceMotion ? 3 : Int(context.date.timeIntervalSinceReferenceDate / Self.step) % keys.count
            VStack(spacing: 12) {
                Text(verbatim: typed[i].isEmpty ? " " : typed[i])
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .padding(.vertical, 4)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                LayoutPreview(highlighted: keys[i])
            }
        }
        .accessibilityHidden(true)
    }
}
