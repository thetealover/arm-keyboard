import SwiftUI

/// What the keyboard has recorded so far, as a tick or an empty circle.
struct StatusPill: View {
    let isDone: Bool
    let doneText: LocalizedStringKey
    let todoText: LocalizedStringKey

    var body: some View {
        Label {
            Text(isDone ? doneText : todoText)
        } icon: {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(isDone ? .green : .secondary)
        }
        .font(.subheadline.weight(.medium))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemBackground), in: Capsule())
    }
}
