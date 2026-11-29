import KeyboardCore
import UIKit

/// Haptics and click sound. Haptics need Full Access; without it the generator is never created or touched.
@MainActor
final class Feedback {
    private let settings: SharedSettings
    private let hasFullAccess: () -> Bool
    private var generator: UIImpactFeedbackGenerator?

    init(settings: SharedSettings, hasFullAccess: @escaping () -> Bool) {
        self.settings = settings
        self.hasFullAccess = hasFullAccess
    }

    private var canVibrate: Bool { hasFullAccess() && settings.hapticsEnabled }

    /// Call on viewWillAppear.
    func prepare() {
        guard canVibrate else { return }
        impactGenerator().prepare()
    }

    /// Call from keyboardView(_:didPress:), delete repeats, and alternate selection.
    func keyPressed() {
        if settings.soundEnabled { UIDevice.current.playInputClick() }
        guard canVibrate else { return }
        let generator = impactGenerator()
        generator.impactOccurred()
        generator.prepare()
    }

    private func impactGenerator() -> UIImpactFeedbackGenerator {
        if let generator { return generator }
        let created = UIImpactFeedbackGenerator(style: .light)
        generator = created
        return created
    }
}
