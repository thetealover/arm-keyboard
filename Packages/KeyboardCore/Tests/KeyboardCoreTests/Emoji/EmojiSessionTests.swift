import Foundation
import Testing

@testable import KeyboardCore

/// A store that accepts writes and keeps nothing, like the App Group seen from a keyboard without Full Access.
private final class UnwritableDefaults: UserDefaults {
    override func set(_ value: Any?, forKey defaultName: String) {}
}
private func writable() -> UserDefaults { UserDefaults(suiteName: "test.\(UUID().uuidString)")! }

@Test func unwritableStoreKeepsMemoryForTheSession() {  // owner device run: Full Access off
    var session = EmojiSession(
        settings: SharedSettings(defaults: UnwritableDefaults(suiteName: "test.\(UUID().uuidString)")!))
    _ = session.open()
    session.recordUse(of: "🦒")
    session.setTone(.medium, for: "👍")
    let reopened = session.open()
    #expect(reopened.frequent == ["🦒"])
    #expect(reopened.tone(for: "👍") == .medium)
}
@Test func writableStoreIsReReadSoAClearInTheAppApplies() {
    let settings = SharedSettings(defaults: writable())
    var session = EmojiSession(settings: settings)
    _ = session.open()
    session.recordUse(of: "🦒")
    #expect(settings.emojiMemory.frequent == ["🦒"])
    settings.clearEmojiMemory()
    #expect(session.open() == EmojiMemory())
}
@Test func rememberingOffRecordsNothing() {
    let settings = SharedSettings(defaults: writable())
    settings.rememberEmoji = false
    var session = EmojiSession(settings: settings)
    _ = session.open()
    session.recordUse(of: "🦒")
    session.setTone(.dark, for: "👍")
    #expect(session.open() == EmojiMemory())
}
@Test func freshSessionNeverOverwritesStoredHistory() {  // final review I-1
    let settings = SharedSettings(defaults: writable())
    var stored = EmojiMemory()
    stored.recordUse(of: "😀")
    stored.setTone(.dark, for: "👍")
    settings.emojiMemory = stored
    var session = EmojiSession(settings: settings)  // keyboard reappeared; page not re-opened
    session.recordUse(of: "🦒")
    #expect(Set(settings.emojiMemory.frequent) == ["😀", "🦒"])
    #expect(settings.emojiMemory.tone(for: "👍") == .dark)
}
