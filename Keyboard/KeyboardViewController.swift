import UIKit
import KeyboardCore

final class KeyboardViewController: UIInputViewController, KeyboardViewDelegate {
    private var engine = TypingEngine()
    private let keyboardView = KeyboardView()
    private let emojiView = EmojiView()
    private var settings = SharedSettings(defaults: nil)
    /// Kept in memory for the session; saved to `settings` when remembering is on and the store exists.
    private var emojiMemory = EmojiMemory()
    private var heightConstraint: NSLayoutConstraint?
    private var feedback = Feedback(settings: SharedSettings(defaults: nil), hasFullAccess: { false })

    /// The root view must be a UIInputView that itself adopts UIInputViewAudioFeedback for
    /// `UIDevice.playInputClick()` to make a sound; adopting it on a subview is not enough.
    override func loadView() {
        let inputView = ClickingInputView(frame: .zero, inputViewStyle: .keyboard)
        inputView.allowsSelfSizing = true
        view = inputView
    }

    private var isPad: Bool { traitCollection.userInterfaceIdiom == .pad }

    override func viewDidLoad() {
        super.viewDidLoad()
        keyboardView.delegate = self
        emojiView.delegate = self
        emojiView.isHidden = true
        for page in [keyboardView, emojiView] as [UIView] {
            page.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(page)
            NSLayoutConstraint.activate([
                page.topAnchor.constraint(equalTo: view.topAnchor),
                page.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                page.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                page.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ])
        }
        let height = view.heightAnchor.constraint(equalToConstant: currentMetrics().height(rows: 5))
        height.priority = UILayoutPriority(999)
        height.isActive = true
        heightConstraint = height
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in self.reload() }
        reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Settings are re-read here, so toggles changed in the app apply the next time the keyboard opens.
        settings = SharedSettings()
        settings.recordKeyboardSeen(hasFullAccess: hasFullAccess, at: .now)
        feedback = Feedback(settings: settings, hasFullAccess: { [weak self] in self?.hasFullAccess ?? false })
        feedback.prepare()
        syncContext()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // iOS holds back touches near the screen edges while it checks for a system edge swipe, so keys at
        // the left and right edges received their touch late (holds on է failed, edge taps felt laggy).
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        keyboardView.cancelInteraction()   // stops delete repeat and any open menu; nothing is committed
        emojiView.cancelInteraction()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let height = currentMetrics().height(rows: 5)
        if heightConstraint?.constant != height {
            heightConstraint?.constant = height
            reload()
        }
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        syncContext()
    }

    // MARK: Engine <-> proxy

    func keyboardView(_ view: KeyboardView, didPress key: Key) { feedback.keyPressed() }

    func keyboardView(_ view: KeyboardView, didCommit key: Key) {
        perform(engine.handle(key.action, at: CACurrentMediaTime()))
    }

    func keyboardView(_ view: KeyboardView, didCommitAlternate action: KeyAction) {
        feedback.keyPressed()   // chosen from a menu, or typed by a hold
        perform(engine.handle(action, at: CACurrentMediaTime()))
    }

    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int) {
        textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
    }

    func keyboardView(_ view: KeyboardView, forwardSystemSwitchTouch event: UIEvent) {
        // Tap: next keyboard. Hold: the system list of keyboards (where Emoji is chosen).
        handleInputModeList(from: view, with: event)
    }

    func keyboardViewDidRepeatDelete(_ view: KeyboardView) {
        feedback.keyPressed()
        perform(engine.handle(.backspace, at: CACurrentMediaTime()))
    }

    private func perform(_ effects: [Effect]) {
        for effect in effects {
            switch effect {
            case .insert(let text): textDocumentProxy.insertText(text)
            case .deleteBackward: textDocumentProxy.deleteBackward()
            case .advanceToNextKeyboard: advanceToNextInputMode()
            case .dismissKeyboard: dismissKeyboard()
            }
        }
        syncContext()
    }

    private func syncContext() {
        engine.contextDidChange(currentContext())
        reload()
    }

    private func currentContext() -> TextContext {
        let mode: CapitalizationMode
        switch textDocumentProxy.autocapitalizationType {
        case .some(.none): mode = .none
        case .some(.words): mode = .words
        case .some(.allCharacters): mode = .allCharacters
        case .some(.sentences), nil: mode = .sentences
        @unknown default: mode = .sentences
        }
        return TextContext(before: textDocumentProxy.documentContextBeforeInput, mode: mode)
    }

    private var returnKind: ReturnKeyKind {
        switch textDocumentProxy.returnKeyType {
        case .search, .google, .yahoo: .search
        case .go: .go
        case .send: .send
        case .done: .done
        case .next, .continue: .next
        case .join: .join
        default: .default
        }
    }

    private var isDark: Bool {
        textDocumentProxy.keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark
    }

    // MARK: View

    private func currentMetrics() -> KeyboardMetrics {
        // iPhone landscape is the only compact-height case; an iPad's orientation comes from its screen.
        let landscape: Bool
        if isPad {
            let bounds = (view.window?.screen ?? UIScreen.main).bounds
            landscape = bounds.width > bounds.height
        } else {
            landscape = traitCollection.verticalSizeClass == .compact
        }
        return .standard(device: isPad ? .pad : .phone, isLandscape: landscape)
    }

    private func reload() {
        if engine.state.showsEmoji {
            if emojiView.isHidden { openEmojiPage() }
            keyboardView.cancelInteraction()
            keyboardView.isHidden = true
            emojiView.isHidden = false
            return
        }
        if !emojiView.isHidden {
            emojiView.cancelInteraction()
            emojiView.isHidden = true
            keyboardView.isHidden = false
        }
        let options = LayoutOptions(showsGlobe: needsInputModeSwitchKey, showsDismiss: isPad)
        let engine = self.engine
        keyboardView.configure(
            layout: ArmenianLayout.layout(for: engine.state.page, options: options),
            metrics: currentMetrics(),
            labels: { engine.label(for: $0) },
            shift: engine.state.shift,
            returnLabel: ReturnKeyLabel.text(for: returnKind),
            isDark: isDark)
    }
}

// MARK: Emoji page

extension KeyboardViewController: EmojiViewDelegate {
    /// Re-reads the stored memory each time the page opens, so a Clear done in the app applies here.
    /// With no store at all, the in-memory copy carries the session.
    private func openEmojiPage() {
        if settings.isAvailable { emojiMemory = settings.rememberEmoji ? settings.emojiMemory : EmojiMemory() }
        emojiView.configure(memory: emojiMemory,
                            maxVersion: EmojiCatalog.maxEmojiVersion(iOS: ProcessInfo.processInfo.operatingSystemVersion),
                            showsGlobe: needsInputModeSwitchKey, showsDismiss: isPad, isDark: isDark,
                            metrics: currentMetrics())
    }

    func emojiView(_ view: EmojiView, didPick text: String, base: String) {
        perform(engine.handle(.symbol(text), at: CACurrentMediaTime()))
        guard settings.rememberEmoji else { return }
        emojiMemory.recordUse(of: base)
        settings.emojiMemory = emojiMemory
        emojiView.memoryDidChange(emojiMemory)
    }

    func emojiView(_ view: EmojiView, didChooseTone tone: SkinTone, for base: String) {
        guard settings.rememberEmoji else { return }
        emojiMemory.setTone(tone, for: base)
        settings.emojiMemory = emojiMemory
        emojiView.memoryDidChange(emojiMemory)
    }

    func emojiViewDidPress(_ view: EmojiView) { feedback.keyPressed() }

    func emojiViewDidTapABC(_ view: EmojiView) {
        perform(engine.handle(.switchPage(.letters), at: CACurrentMediaTime()))
    }

    func emojiViewDidDelete(_ view: EmojiView) {
        perform(engine.handle(.backspace, at: CACurrentMediaTime()))
    }

    func emojiViewDidTapDismiss(_ view: EmojiView) { dismissKeyboard() }

    func emojiView(_ view: EmojiView, forwardSystemSwitchTouch event: UIEvent) {
        handleInputModeList(from: view, with: event)
    }
}

/// Root view of the keyboard: opts in to the system key click.
final class ClickingInputView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}
