import Foundation

/// The built-in words, most frequent first. Words are kept sorted by their folded form, so the words starting with
/// a prefix are one contiguous range found by binary search.
public struct WordList: Sendable {
    public static let empty = WordList(words: [])

    /// Folded forms, sorted.
    private let keys: [String]
    /// Spelling and frequency rank (0 = most frequent) for each key.
    private let entries: [(word: String, rank: Int)]

    /// `words` most frequent first; a later word with the same folded form as an earlier one is dropped.
    public init(words: [String]) {
        var seen = Set<String>()
        var rows: [(key: String, word: String, rank: Int)] = []
        for word in words {
            let key = ArmenianWord.folded(word)
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            rows.append((key, word, rows.count))
        }
        rows.sort { $0.key < $1.key }
        keys = rows.map(\.key)
        entries = rows.map { ($0.word, $0.rank) }
    }

    /// UTF-8, one word per line, most frequent first; blank lines are skipped. nil when the file can't be read.
    public init?(contentsOf url: URL) {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        self.init(words: text.split(whereSeparator: \.isNewline).map(String.init))
    }

    public var count: Int { keys.count }

    public func contains(folded: String) -> Bool {
        let i = lowerBound(folded)
        return i < keys.count && keys[i] == folded
    }

    /// Words whose folded form starts with `prefix` (already folded), most frequent first, never one whose folded
    /// form is `prefix` itself.
    public func completions(ofFolded prefix: String, limit: Int) -> [String] {
        guard limit > 0, !prefix.isEmpty else { return [] }
        var best: [(word: String, rank: Int)] = []
        var i = lowerBound(prefix)
        while i < keys.count, keys[i].hasPrefix(prefix) {
            if keys[i] != prefix {
                let entry = entries[i]
                if best.count < limit || entry.rank < best[best.count - 1].rank {
                    let at = best.firstIndex { $0.rank > entry.rank } ?? best.count
                    best.insert(entry, at: at)
                    if best.count > limit { best.removeLast() }
                }
            }
            i += 1
        }
        return best.map(\.word)
    }

    private func lowerBound(_ key: String) -> Int {
        var low = 0
        var high = keys.count
        while low < high {
            let mid = (low + high) / 2
            if keys[mid] < key { low = mid + 1 } else { high = mid }
        }
        return low
    }
}

/// Loads the built-in list once per keyboard process, however many keyboards ask while it is loading (iOS may
/// create a new keyboard controller for each appearance).
@MainActor
public final class WordListLoader {
    public static let shared = WordListLoader()

    /// The one load, finished or still running.
    private var loading: Task<WordList, Never>?

    public init() {}

    /// Runs `load` off the main thread the first time; later calls, including ones made while it runs, get the
    /// same list.
    public func list(_ load: @escaping @Sendable () -> WordList) async -> WordList {
        if let loading { return await loading.value }
        let task = Task.detached(priority: .userInitiated, operation: load)
        loading = task
        return await task.value
    }
}
