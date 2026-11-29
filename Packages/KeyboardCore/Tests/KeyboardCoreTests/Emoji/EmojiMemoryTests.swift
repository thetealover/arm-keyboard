import Foundation
import Testing

@testable import KeyboardCore

private func tempDefaults() -> UserDefaults { UserDefaults(suiteName: "test.\(UUID().uuidString)")! }

@Test func frequentOrdersByCountThenRecency() {
    var m = EmojiMemory()
    m.recordUse(of: "😀")
    m.recordUse(of: "👍")
    m.recordUse(of: "👍")
    m.recordUse(of: "❤️")
    #expect(m.frequent == ["👍", "❤️", "😀"])
}
@Test func newEmojiAlwaysGetsIntoAFullStore() {  // Review Focus 2
    var m = EmojiMemory()
    let thirty = (0..<30).map { String(UnicodeScalar(0x1F600 + $0)!) }
    for e in thirty {
        m.recordUse(of: e)
        m.recordUse(of: e)
    }
    m.recordUse(of: "🇦🇲")
    #expect(m.frequent.count == 30)
    #expect(m.frequent.contains("🇦🇲"))
    #expect(!m.frequent.contains(thirty[0]))
}
@Test func tonesAreRememberedAndCapped() {
    var m = EmojiMemory()
    m.setTone(.medium, for: "👍")
    #expect(m.tone(for: "👍") == .medium)
    for i in 0..<30 { m.setTone(.dark, for: String(UnicodeScalar(0x1F466 + i)!)) }
    #expect(m.tone(for: "👍") == .none)
}
@Test func switchOffDeletesAndBlocksWrites() {  // Review Focus 3
    let s = SharedSettings(defaults: tempDefaults())
    var m = EmojiMemory()
    m.recordUse(of: "😀")
    s.emojiMemory = m
    s.rememberEmoji = false
    #expect(s.emojiMemory == EmojiMemory())
    s.emojiMemory = m
    #expect(s.emojiMemory == EmojiMemory())
    s.rememberEmoji = true
    #expect(s.emojiMemory == EmojiMemory())
    s.emojiMemory = m
    #expect(s.emojiMemory.frequent == ["😀"])
    s.clearEmojiMemory()
    #expect(s.emojiMemory == EmojiMemory())
    #expect(s.rememberEmoji)
}
@Test func unreadableStoreGivesEmptyMemory() {  // Review Focus 4
    let s = SharedSettings(defaults: nil)
    var m = EmojiMemory()
    m.recordUse(of: "😀")
    s.emojiMemory = m
    #expect(s.emojiMemory == EmojiMemory())
    #expect(s.rememberEmoji)
}
