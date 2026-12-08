import KeyboardCore
import UIKit

/// Wires the views to `KeyboardSession` and performs what only a controller can: switching and dismissing
/// the keyboard, the system keyboard list, feedback, sizing and appearance.
final class KeyboardViewController: UIInputViewController, KeyboardViewDelegate {
    private lazy var session = KeyboardSession(
        proxy: SystemTextProxy(controller: self),
        settings: SharedSettings(defaults: nil))
    private let keyboardView = KeyboardView()
    private let emojiView = EmojiView()
    private var heightConstraint: NSLayoutConstraint?
    private var feedback = Feedback(settings: SharedSettings(defaults: nil), hasFullAccess: { false })
    /// The letters layout picked in the app; re-read each time the keyboard appears.
    private var letterLayout = LetterLayout.tenColumns
    /// The built-in words, read once per keyboard process; iOS may create a new controller for each appearance.
    private static var wordList: WordList?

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
        loadWordList()
    }

    /// Reads the word file off the main thread, so opening the keyboard never waits on it; until it is in, the
    /// bar shows learned words only.
    private func loadWordList() {
        if let list = Self.wordList {
            session.setWordList(list)
            return
        }
        Task { [weak self] in
            let list = await Task.detached(priority: .userInitiated) { () -> WordList in
                guard let url = Bundle.main.url(forResource: "words", withExtension: "txt") else { return .empty }
                return WordList(contentsOf: url) ?? .empty
            }.value
            Self.wordList = list
            guard let self else { return }
            self.session.setWordList(list)
            self.reload()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Settings are re-read here, so toggles and the layout changed in the app apply the next time the
        // keyboard opens.
        let settings = SharedSettings()
        letterLayout = settings.letterLayout
        settings.recordKeyboardSeen(hasFullAccess: hasFullAccess, at: .now)
        session.settingsDidChange(settings)
        // The emoji page may still be showing from before the keyboard was dismissed: rebuild it from the
        // current store and settings (a Clear or switch change in the app, appearance, size).
        if session.state.showsEmoji { openEmojiPage() }
        feedback = Feedback(settings: settings, hasFullAccess: { [weak self] in self?.hasFullAccess ?? false })
        feedback.prepare()
        session.textDidChange()
        reload()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // iOS holds back touches near the screen edges while it checks for a system edge swipe, so keys at
        // the left and right edges received their touch late (holds on է failed, edge taps felt laggy).
        for recognizer in view.window?.gestureRecognizers ?? [] { recognizer.delaysTouchesBegan = false }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        keyboardView.cancelInteraction()  // stops delete repeat and any open menu; nothing is committed
        emojiView.cancelInteraction()
        session.keyboardWillDisappear()  // saves learned words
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
        session.textDidChange()
        reload()
    }

    // MARK: Keys

    func keyboardView(_ view: KeyboardView, didPress key: Key) { feedback.keyPressed() }

    func keyboardView(_ view: KeyboardView, didCommit key: Key) {
        perform(key.action)
    }

    func keyboardView(_ view: KeyboardView, didCommitAlternate action: KeyAction) {
        feedback.keyPressed()  // chosen from a menu, or typed by a hold
        perform(action)
    }

    func keyboardViewDidBeginCursorDrag(_ view: KeyboardView) {
        session.beginCursorDrag()
    }

    func keyboardView(_ view: KeyboardView, didMoveCursorBy offset: Int) {
        session.moveCursor(by: offset)
    }

    func keyboardView(_ view: KeyboardView, didMoveCursorLines lines: Int) {
        session.moveCursor(lines: lines)
    }

    func keyboardView(_ view: KeyboardView, forwardSystemSwitchTouch event: UIEvent) {
        // Tap: next keyboard. Hold: the system list of keyboards (where Emoji is chosen).
        handleInputModeList(from: view, with: event)
    }

    func keyboardView(_ view: KeyboardView, didPickSuggestion word: String) {
        feedback.keyPressed()
        session.pickSuggestion(word)
        reload()
    }

    func keyboardViewDidRepeatDelete(_ view: KeyboardView) {
        feedback.keyPressed()
        perform(.backspace)
    }

    private func perform(_ action: KeyAction) {
        handle(session.perform(action, at: CACurrentMediaTime()))
    }

    private func handle(_ requests: [SystemRequest]) {
        for request in requests {
            switch request {
            case .advanceToNextKeyboard: advanceToNextInputMode()
            case .dismissKeyboard: dismissKeyboard()
            }
        }
        reload()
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
        if session.state.showsEmoji {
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
        let session = self.session
        keyboardView.configure(
            layout: letterLayout.layout(for: session.state.page, options: options),
            metrics: currentMetrics(),
            labels: { session.label(for: $0) },
            shift: session.state.shift,
            returnLabel: session.returnLabel,
            isDark: isDark,
            suggestions: SuggestionBar.slots(session.suggestions))
    }
}

// MARK: Emoji page

extension KeyboardViewController: EmojiViewDelegate {
    private func openEmojiPage() {
        emojiView.configure(
            memory: session.openEmojiPage(),
            maxVersion: EmojiCatalog.maxEmojiVersion(iOS: ProcessInfo.processInfo.operatingSystemVersion),
            showsGlobe: needsInputModeSwitchKey, showsDismiss: isPad, isDark: isDark,
            metrics: currentMetrics())
    }

    func emojiView(_ view: EmojiView, didPick text: String, base: String) {
        emojiView.memoryDidChange(session.pickEmoji(text, base: base))
        reload()
    }

    func emojiView(_ view: EmojiView, didChooseTone tone: SkinTone, for base: String) {
        emojiView.memoryDidChange(session.chooseTone(tone, for: base))
    }

    func emojiViewDidPress(_ view: EmojiView) { feedback.keyPressed() }

    func emojiViewDidTapABC(_ view: EmojiView) {
        perform(.switchPage(.letters))
    }

    func emojiViewDidDelete(_ view: EmojiView) {
        perform(.backspace)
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
