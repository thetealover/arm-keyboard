import Foundation

/// What the emoji page remembers: use counts for at most 30 base emoji and a chosen tone for at most 30.
/// Recency is an increasing counter, never a timestamp. Nothing else is kept.
public struct EmojiMemory: Codable, Equatable, Sendable {
    public static let capacity = 30

    private struct Use: Codable, Equatable, Sendable {
        var count: Int
        var last: UInt64
    }
    private struct Choice: Codable, Equatable, Sendable {
        var tone: SkinTone
        var last: UInt64
    }

    private var uses: [String: Use] = [:]
    private var tones: [String: Choice] = [:]
    private var clock: UInt64 = 0

    public init() {}

    /// Counts a use. A new emoji in a full store evicts the least recently used one, so it always gets in.
    public mutating func recordUse(of base: String) {
        clock += 1
        if var use = uses[base] {
            use.count += 1
            use.last = clock
            uses[base] = use
            return
        }
        if uses.count >= Self.capacity, let oldest = uses.min(by: { $0.value.last < $1.value.last })?.key {
            uses[oldest] = nil
        }
        uses[base] = Use(count: 1, last: clock)
    }

    /// Base emoji by use count, ties going to the most recent.
    public var frequent: [String] {
        uses.sorted { a, b in
            a.value.count != b.value.count ? a.value.count > b.value.count : a.value.last > b.value.last
        }.map(\.key)
    }

    public func tone(for base: String) -> SkinTone { tones[base]?.tone ?? .none }

    /// `.none` forgets the choice. A new choice in a full store evicts the least recently set one.
    public mutating func setTone(_ tone: SkinTone, for base: String) {
        clock += 1
        guard tone != .none else {
            tones[base] = nil
            return
        }
        if tones[base] == nil, tones.count >= Self.capacity,
            let oldest = tones.min(by: { $0.value.last < $1.value.last })?.key
        {
            tones[oldest] = nil
        }
        tones[base] = Choice(tone: tone, last: clock)
    }
}

extension SharedSettings {
    private static let rememberEmojiKey = "rememberEmoji"
    private static let emojiMemoryKey = "emojiMemory"

    /// Default true. Turning it off deletes the stored memory; while off, nothing is stored.
    public var rememberEmoji: Bool {
        get { (defaultsStore?.object(forKey: Self.rememberEmojiKey) as? Bool) ?? true }
        nonmutating set {
            defaultsStore?.set(newValue, forKey: Self.rememberEmojiKey)
            if !newValue { clearEmojiMemory() }
        }
    }

    /// Empty when nothing is stored or the store is unreadable. Writes are ignored while `rememberEmoji` is off.
    public var emojiMemory: EmojiMemory {
        get {
            guard let data = defaultsStore?.data(forKey: Self.emojiMemoryKey),
                let memory = try? JSONDecoder().decode(EmojiMemory.self, from: data)
            else { return EmojiMemory() }
            return memory
        }
        nonmutating set {
            guard rememberEmoji, let data = try? JSONEncoder().encode(newValue) else { return }
            defaultsStore?.set(data, forKey: Self.emojiMemoryKey)
        }
    }

    public func clearEmojiMemory() {
        defaultsStore?.removeObject(forKey: Self.emojiMemoryKey)
    }
}
