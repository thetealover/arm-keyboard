import Foundation
import Testing

@testable import KeyboardCore

@MainActor
private func session(_ proxy: FakeTextProxy) -> KeyboardSession {
    KeyboardSession(proxy: proxy, settings: SharedSettings(defaults: nil))
}

@MainActor @Test func capitalisesAtFieldStartAndAfterArmenianFullStop() {
    let proxy = FakeTextProxy()
    let s = session(proxy)
    s.textDidChange()
    _ = s.perform(.letter(Letter("բ")), at: 0)
    #expect(proxy.text == "Բ")
    _ = s.perform(.letter(Letter("ա")), at: 1)
    #expect(proxy.text == "Բա")
    _ = s.perform(.symbol("։"), at: 2)
    _ = s.perform(.space, at: 3)
    _ = s.perform(.letter(Letter("ո")), at: 4)
    #expect(proxy.text == "Բա։ Ո")
}
@MainActor @Test func systemKeysReachTheControllerAndTypeNothing() {
    let proxy = FakeTextProxy()
    let s = session(proxy)
    #expect(s.perform(.nextKeyboard, at: 0) == [.advanceToNextKeyboard])
    #expect(s.perform(.dismissKeyboard, at: 0) == [.dismissKeyboard])
    #expect(proxy.text.isEmpty)
}
@MainActor @Test func returnLabelFollowsTheField() {
    let proxy = FakeTextProxy()
    proxy.returnKind = .send
    #expect(session(proxy).returnLabel == "Ուղարկել")
}
@MainActor @Test func noAutoCapitalInUsernameFields() {
    let proxy = FakeTextProxy()
    proxy.capitalization = .none
    let s = session(proxy)
    s.textDidChange()
    _ = s.perform(.letter(Letter("ա")), at: 0)
    #expect(proxy.text == "ա")
}
@MainActor @Test func emojiPickInsertsAndIsRememberedForTheSession() {
    let proxy = FakeTextProxy()
    let s = session(proxy)
    _ = s.perform(.emojiKeyboard, at: 0)
    _ = s.openEmojiPage()
    #expect(s.pickEmoji("🦒", base: "🦒").frequent == ["🦒"])
    #expect(proxy.text == "🦒")
    _ = s.perform(.switchPage(.letters), at: 1)
    #expect(!s.state.showsEmoji)
}
@MainActor @Test func deleteAndCursorReachTheProxy() {
    let proxy = FakeTextProxy()
    proxy.text = "աբ"
    let s = session(proxy)
    _ = s.perform(.backspace, at: 0)
    #expect(proxy.text == "ա")
    s.moveCursor(by: -1)
    #expect(proxy.cursorMoves == [-1])
}
@MainActor @Test func verticalCursorDragUsesTheTextAroundTheCursorAtDragStart() {
    let proxy = FakeTextProxy()
    proxy.text = "ab\ncd"
    proxy.after = "ef"
    let s = session(proxy)
    s.beginCursorDrag()
    proxy.text = "stale"  // hosts update their shared text late; the drag keeps its own copy
    s.moveCursor(lines: -1)
    s.moveCursor(lines: -1)  // no line above: nothing sent
    s.moveCursor(by: 1)
    #expect(proxy.cursorMoves == [-3, 1])
}
@MainActor @Test func settingsChangeKeepsPageAndShift() {
    let proxy = FakeTextProxy()
    let s = session(proxy)
    _ = s.perform(.shift, at: 0)
    _ = s.perform(.switchPage(.numbers), at: 1)
    s.settingsDidChange(SharedSettings(defaults: nil))
    #expect(s.state == KeyboardState(page: .numbers, shift: .on))
}
@MainActor @Test func hostCallingBackDuringAnEditDoesNotCrash() {  // review: synchronous textDidChange
    let proxy = FakeTextProxy()
    let holder = SessionHolder(proxy: proxy)
    proxy.onEdit = { holder.session.textDidChange() }
    _ = holder.session.perform(.letter(Letter("ա")), at: 0)
    #expect(proxy.text == "ա")  // no context read yet, so no automatic capital
}

/// Owns the session the way the keyboard's controller does (a stored property of a class).
@MainActor private final class SessionHolder {
    let session: KeyboardSession
    init(proxy: FakeTextProxy) { session = KeyboardSession(proxy: proxy, settings: SharedSettings(defaults: nil)) }
}
@MainActor @Test func noAutoCapitalWhenTurnedOffInTheApp() {  // owner: a toggle in the app, on by default
    let proxy = FakeTextProxy()
    let d = UserDefaults(suiteName: "test.\(UUID().uuidString)")!
    let settings = SharedSettings(defaults: d)
    settings.autoCapitalization = false
    let s = KeyboardSession(proxy: proxy, settings: settings)
    s.textDidChange()
    _ = s.perform(.letter(Letter("բ")), at: 0)
    #expect(proxy.text == "բ")
    // Turned back on: the next time the keyboard appears, the field start capitalises again.
    settings.autoCapitalization = true
    proxy.text = ""
    s.settingsDidChange(settings)
    s.textDidChange()
    _ = s.perform(.letter(Letter("բ")), at: 1)
    #expect(proxy.text == "Բ")
}
@MainActor @Test func theOuKeyIsUndoneByOneBackspace() {  // owner, 2026-12-08
    let proxy = FakeTextProxy()
    proxy.capitalization = .none
    proxy.text = "կ"
    let s = session(proxy)
    s.textDidChange()
    _ = s.perform(.letter(Letter(lower: "ու", title: "Ու", upper: "ՈՒ")), at: 0)
    #expect(proxy.text == "կու")
    _ = s.perform(.backspace, at: 1)
    #expect(proxy.text == "կ")
}
