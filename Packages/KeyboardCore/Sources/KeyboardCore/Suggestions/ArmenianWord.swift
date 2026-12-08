import Foundation

/// The word being typed, as it stands just before the cursor.
public struct TypedWord: Equatable, Sendable {
    /// As in the field, marks included: `text.count` characters to delete to replace it.
    public let text: String
    /// Marks removed: what is matched and learned.
    public let letters: String
    public init(text: String, letters: String) {
        self.text = text
        self.letters = letters
    }
}

/// What counts as an Armenian word, and the case and spelling rules suggestions follow.
public enum ArmenianWord {
    public static func isLetter(_ c: Character) -> Bool {
        guard c.unicodeScalars.count == 1, let v = c.unicodeScalars.first?.value else { return false }
        return (0x0531...0x0556).contains(v) || (0x0561...0x0587).contains(v)
    }

    /// Stress, emphasis and question marks that sit inside words (՛ ՜ ՞), and the apostrophe ՚.
    public static func isIgnoredMark(_ c: Character) -> Bool {
        c == "\u{055B}" || c == "\u{055C}" || c == "\u{055E}" || c == "\u{055A}"
    }

    /// The run of letters and marks ending at the cursor. nil when the host gives no text, the run has no letter,
    /// or the cursor is inside a word (`after` starts with a letter or a mark, as in `ինչո|՞ւ`).
    public static func current(before: String?, after: String?) -> TypedWord? {
        guard let before else { return nil }
        if let next = after?.first, isLetter(next) || isIgnoredMark(next) { return nil }
        let run = before.reversed().prefix { isLetter($0) || isIgnoredMark($0) }
        let text = String(run.reversed())
        let letters = text.filter(isLetter)
        return letters.isEmpty ? nil : TypedWord(text: text, letters: letters)
    }

    /// Lowercased, with every `և` spelled `եվ`: the form both sources are matched and stored by.
    public static func folded(_ word: String) -> String {
        word.lowercased().replacingOccurrences(of: "և", with: "եվ")
    }

    /// First letter capital, in the keyboard's forms: `և` → `Եվ` (Unicode would give `Եւ`).
    public static func capitalizedFirst(_ word: String) -> String {
        guard let first = word.first else { return word }
        let head = first == "և" ? "Եվ" : first.uppercased()
        return head + word.dropFirst()
    }

    /// All capitals, in the keyboard's forms: `և` → `ԵՎ` (Unicode would give `ԵՒ`).
    public static func allCapitals(_ word: String) -> String {
        word.replacingOccurrences(of: "և", with: "եվ").uppercased()
    }

    /// `word` in the case of `typed` (marks removed). A lowercase `typed` leaves `word` as stored, so a name keeps
    /// its capital.
    public static func matchCase(_ word: String, typed: String, capsLock: Bool) -> String {
        if capsLock || (typed.count >= 2 && typed.allSatisfy(\.isUppercase)) { return allCapitals(word) }
        if typed.first?.isUppercase == true { return capitalizedFirst(word) }
        return word
    }
}
