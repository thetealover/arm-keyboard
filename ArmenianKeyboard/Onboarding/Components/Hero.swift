import SwiftUI

/// A large SF Symbol in a soft accent circle, at the top of a walkthrough step.
struct Hero: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 46, weight: .medium))
            .foregroundStyle(Color.accentColor)
            .frame(width: 104, height: 104)
            .background(Color.accentColor.opacity(0.14), in: Circle())
            .accessibilityHidden(true)
    }
}
