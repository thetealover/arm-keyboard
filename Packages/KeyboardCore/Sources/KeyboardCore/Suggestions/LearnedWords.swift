import Foundation

/// The words the user has typed: at most 5,000 learned words and 1,000 candidates, each with a use count and a
/// recency counter, never a timestamp. A word in the built-in list is learned on its first use; any other word
/// is a candidate (never suggested) until its third use. Keeping candidates apart stops pending words from
/// pushing learned ones out.
public struct LearnedWords: Codable, Equatable, Sendable {
    public static let capacity = 5_000
    public static let candidateCapacity = 1_000
    public static let threshold = 3

    private struct Entry: Codable, Equatable, Sendable {
        var count = 0
        var last: UInt64 = 0
        /// Lowercased spelling → uses, so `Երևան` and `Երեվան` are one word shown as the user spells it most.
        var spellings: [String: Int] = [:]
        /// nil until a use says something: true while every informative use started with a capital (a name).
        var isName: Bool?
    }

    /// Keyed by folded form.
    private var learned: [String: Entry] = [:]
    private var candidates: [String: Entry] = [:]
    private var clock: UInt64 = 0

    public init() {}

    public var learnedCount: Int { learned.count }
    public var candidateCount: Int { candidates.count }

    public func contains(folded: String) -> Bool { learned[folded] != nil }

    /// `word`: letters as typed, marks removed. `isKnown`: in the built-in list. `startsCapitalised`: nil when
    /// auto-capitalisation would have capitalised it anyway, so the capital says nothing about names.
    public mutating func recordUse(of word: String, isKnown: Bool, startsCapitalised: Bool?) {
        let key = ArmenianWord.folded(word)
        guard !key.isEmpty else { return }
        clock += 1
        if var entry = learned[key] {
            use(&entry, word, startsCapitalised)
            learned[key] = entry
            return
        }
        var entry = candidates.removeValue(forKey: key) ?? Entry()
        use(&entry, word, startsCapitalised)
        if isKnown || entry.count >= Self.threshold {
            Self.insert(entry, for: key, into: &learned, capacity: Self.capacity)
        } else {
            Self.insert(entry, for: key, into: &candidates, capacity: Self.candidateCapacity)
        }
    }

    /// Learned words whose folded form starts with `prefix` and isn't equal to it: by use count, ties to the most
    /// recent. Spelled as the user spells them most, with a capital first letter for names.
    public func completions(ofFolded prefix: String, limit: Int) -> [String] {
        guard limit > 0, !prefix.isEmpty else { return [] }
        return
            learned
            .filter { $0.key.hasPrefix(prefix) && $0.key != prefix }
            .map(\.value)
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.last > $1.last }
            .prefix(limit)
            .map(Self.display)
    }

    private func use(_ entry: inout Entry, _ word: String, _ startsCapitalised: Bool?) {
        entry.count += 1
        entry.last = clock
        entry.spellings[word.lowercased(), default: 0] += 1
        if let capital = startsCapitalised { entry.isName = (entry.isName ?? true) && capital }
    }

    /// A new word in a full store evicts the least recently used one, so it always gets in.
    private static func insert(_ entry: Entry, for key: String, into store: inout [String: Entry], capacity: Int) {
        if store[key] == nil, store.count >= capacity, let oldest = store.min(by: { $0.value.last < $1.value.last }) {
            store[oldest.key] = nil
        }
        store[key] = entry
    }

    private static func display(_ entry: Entry) -> String {
        let spelling =
            entry.spellings.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }?.key ?? ""
        return entry.isName == true ? ArmenianWord.capitalizedFirst(spelling) : spelling
    }
}

extension SharedSettings {
    private static let wordSuggestionsKey = "wordSuggestions"
    private static let rememberWordsKey = "rememberWords"
    private static let learnedWordsKey = "learnedWords"

    /// The suggestion bar. Default true. While off, the keyboard neither shows suggestions nor learns.
    public var wordSuggestions: Bool {
        get { (defaultsStore?.object(forKey: Self.wordSuggestionsKey) as? Bool) ?? true }
        nonmutating set { defaultsStore?.set(newValue, forKey: Self.wordSuggestionsKey) }
    }

    /// Default true. Turning it off deletes the learned words; while off, nothing is stored.
    public var rememberWords: Bool {
        get { (defaultsStore?.object(forKey: Self.rememberWordsKey) as? Bool) ?? true }
        nonmutating set {
            defaultsStore?.set(newValue, forKey: Self.rememberWordsKey)
            if !newValue { clearLearnedWords() }
        }
    }

    /// Whether learned words may be kept at all.
    var learnsWords: Bool { wordSuggestions && rememberWords }

    /// Empty when nothing is stored or the store is unreadable. Writes are ignored while either switch is off.
    public var learnedWords: LearnedWords {
        get {
            guard let data = defaultsStore?.data(forKey: Self.learnedWordsKey),
                let words = try? JSONDecoder().decode(LearnedWords.self, from: data)
            else { return LearnedWords() }
            return words
        }
        nonmutating set { _ = storeLearnedWords(newValue) }
    }

    /// Writes and reads the bytes back; false when the store kept nothing (Full Access off). Comparing bytes
    /// avoids decoding the whole store again.
    func storeLearnedWords(_ words: LearnedWords) -> Bool {
        guard learnsWords, let store = defaultsStore, let data = try? JSONEncoder().encode(words) else { return false }
        store.set(data, forKey: Self.learnedWordsKey)
        return store.data(forKey: Self.learnedWordsKey) == data
    }

    public func clearLearnedWords() {
        defaultsStore?.removeObject(forKey: Self.learnedWordsKey)
    }
}
