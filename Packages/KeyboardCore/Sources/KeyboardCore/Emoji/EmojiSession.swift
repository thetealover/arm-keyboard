import Foundation

/// The emoji memory as the keyboard sees it during one session.
///
/// With a working store, the memory is re-read each time the page opens, so a Clear done in the app applies.
/// Without one — no App Group, or Full Access off, where iOS accepts writes but keeps nothing — the session keeps
/// its own copy, so Frequently Used and tones still work until the keyboard is closed.
public struct EmojiSession {
    private let settings: SharedSettings
    private var memory = EmojiMemory()
    private var storeWorks: Bool
    /// Whether `memory` reflects the store yet; a change before the first `open()` loads it first,
    /// so a fresh session can never write a near-empty memory over the stored history.
    private var loaded = false

    public init(settings: SharedSettings) {
        self.settings = settings
        self.storeWorks = settings.isAvailable
    }

    /// Call when the page opens; returns what to show.
    public mutating func open() -> EmojiMemory {
        guard settings.rememberEmoji else {
            memory = EmojiMemory()
            return memory
        }
        if storeWorks { memory = settings.emojiMemory }
        loaded = true
        return memory
    }

    public var current: EmojiMemory { memory }

    public mutating func recordUse(of base: String) {
        guard settings.rememberEmoji else { return }
        if !loaded { _ = open() }
        memory.recordUse(of: base)
        save()
    }

    public mutating func setTone(_ tone: SkinTone, for base: String) {
        guard settings.rememberEmoji else { return }
        if !loaded { _ = open() }
        memory.setTone(tone, for: base)
        save()
    }

    /// Writes, then reads back: a store that kept nothing is not trusted again this session.
    private mutating func save() {
        guard storeWorks else { return }
        settings.emojiMemory = memory
        if settings.emojiMemory != memory { storeWorks = false }
    }
}
