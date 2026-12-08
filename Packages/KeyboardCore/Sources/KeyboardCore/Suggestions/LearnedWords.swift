import Foundation

/// The words the user has typed: at most 5,000 learned words and 1,000 candidates, each with a use count and a
/// recency counter, never a timestamp. A word in the built-in list is learned on its first use; any other word
/// is a candidate (never suggested) until its third use. Keeping candidates apart stops pending words from
/// pushing learned ones out.
public struct LearnedWords: Equatable, Sendable {
    public static let capacity = 5_000
    public static let candidateCapacity = 1_000
    public static let threshold = 3

    private struct Entry: Equatable, Sendable {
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
        // Tabs and newlines would break the stored format; the keyboard only passes letters anyway.
        guard !key.isEmpty, !word.contains(where: { $0 == "\t" || $0.isNewline }) else { return }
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
        // All capitals say nothing about spelling (ԵՎ could be և or եվ); they only count when nothing else has.
        let allCapitals = word.count >= 2 && word.allSatisfy(\.isUppercase)
        if !allCapitals || entry.spellings.isEmpty { entry.spellings[word.lowercased(), default: 0] += 1 }
        if let capital = startsCapitalised { entry.isName = (entry.isName ?? true) && capital }
    }

    /// A new word in a full store evicts the least recently used one, so it always gets in.
    private static func insert(_ entry: Entry, for key: String, into store: inout [String: Entry], capacity: Int) {
        if store[key] == nil, store.count >= capacity, let oldest = store.min(by: { $0.value.last < $1.value.last }) {
            store[oldest.key] = nil
        }
        store[key] = entry
    }

    // MARK: Stored form

    /// One line per word, tab-separated, UTF-8: `L|C key count last name spelling uses [spelling uses …]`, after a
    /// `1 clock` header (`1` is the format). JSON took about 20 ms each way for a full store on a Mac, too slow
    /// for a key press; this takes a few.
    public func serialized() -> Data {
        var out: [UInt8] = []
        out.reserveCapacity(64 * (learned.count + candidates.count) + 32)
        func field(_ text: String) {
            out.append(0x09)
            out.append(contentsOf: text.utf8)
        }
        out.append(contentsOf: "1\t\(clock)".utf8)
        for (kind, store) in [("L", learned), ("C", candidates)] {
            for (key, entry) in store {
                out.append(0x0A)
                out.append(contentsOf: kind.utf8)
                field(key)
                field(String(entry.count))
                field(String(entry.last))
                field(entry.isName.map { $0 ? "1" : "0" } ?? "-")
                for (spelling, uses) in entry.spellings {
                    field(spelling)
                    field(String(uses))
                }
            }
        }
        return Data(out)
    }

    /// nil when `data` is not in the stored form.
    public init?(serialized data: Data) {
        let bytes = [UInt8](data)
        let lines = bytes.split(separator: 0x0A)
        guard let header = lines.first else { return nil }
        let head = header.split(separator: 0x09)
        guard head.count == 2, head[0].elementsEqual("1".utf8), let clock = Self.number(head[1]) else { return nil }
        self.clock = UInt64(clock)
        learned.reserveCapacity(Self.capacity)
        candidates.reserveCapacity(Self.candidateCapacity)
        for line in lines.dropFirst() {
            let f = line.split(separator: 0x09, omittingEmptySubsequences: false)
            guard f.count >= 7, f.count % 2 == 1, f[0].count == 1, let count = Self.number(f[2]),
                let last = Self.number(f[3]), f[4].count == 1
            else { return nil }
            let name = f[4].first!
            var entry = Entry(count: count, last: UInt64(last), isName: name == 0x2D ? nil : name == 0x31)
            for i in stride(from: 5, to: f.count, by: 2) {
                guard let uses = Self.number(f[i + 1]) else { return nil }
                entry.spellings[String(decoding: f[i], as: UTF8.self)] = uses
            }
            let key = String(decoding: f[1], as: UTF8.self)
            switch f[0].first {
            case 0x4C: learned[key] = entry  // L
            case 0x43: candidates[key] = entry  // C
            default: return nil
            }
        }
    }

    /// A non-negative decimal number from ASCII digits; nil for anything else.
    private static func number(_ digits: ArraySlice<UInt8>) -> Int? {
        guard !digits.isEmpty, digits.count < 19 else { return nil }
        var value = 0
        for d in digits {
            guard (0x30...0x39).contains(d) else { return nil }
            value = value * 10 + Int(d - 0x30)
        }
        return value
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
    private static let learnedWordsGenerationKey = "learnedWordsGeneration"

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
                let words = LearnedWords(serialized: data)
            else { return LearnedWords() }
            return words
        }
        nonmutating set { _ = storeLearnedWords(newValue) }
    }

    /// Like `learnedWords`, but nil when something is stored that can't be read (e.g. from a later version), so
    /// the keyboard can leave it alone instead of saving over it.
    func readLearnedWords() -> LearnedWords? {
        guard let data = defaultsStore?.data(forKey: Self.learnedWordsKey) else { return LearnedWords() }
        return LearnedWords(serialized: data)
    }

    /// Writes and reads the bytes back; false when the store kept nothing (Full Access off). Comparing bytes
    /// avoids decoding the whole store again.
    func storeLearnedWords(_ words: LearnedWords) -> Bool {
        guard learnsWords, let store = defaultsStore else { return false }
        let data = words.serialized()
        store.set(data, forKey: Self.learnedWordsKey)
        return store.data(forKey: Self.learnedWordsKey) == data
    }

    /// Deletes the learned words and bumps `learnedWordsGeneration`, so a keyboard open elsewhere (iPad
    /// multitasking) drops its copy instead of writing it back.
    public func clearLearnedWords() {
        defaultsStore?.removeObject(forKey: Self.learnedWordsKey)
        defaultsStore?.set(learnedWordsGeneration + 1, forKey: Self.learnedWordsGenerationKey)
    }

    /// Counts "Forget learned words" (and "Remember my words" turned off) over the life of the store.
    var learnedWordsGeneration: Int { defaultsStore?.integer(forKey: Self.learnedWordsGenerationKey) ?? 0 }
}
