import Foundation

/// The emoji page's sections, in the order Apple's emoji keyboard shows them.
public enum EmojiCategory: Int, CaseIterable, Sendable {
    case frequent, smileysPeople, animalsNature, foodDrink, activity, travelPlaces, objects, symbols, flags

    /// Shown in the header strip; Armenian like the rest of the keyboard.
    public var title: String {
        switch self {
        case .frequent: "Հաճախ օգտագործվող"
        case .smileysPeople: "Սմայլիկներ և մարդիկ"
        case .animalsNature: "Կենդանիներ և բնություն"
        case .foodDrink: "Սնունդ և խմիչք"
        case .activity: "Զբաղմունքներ"
        case .travelPlaces: "Ճամփորդություն և վայրեր"
        case .objects: "Առարկաներ"
        case .symbols: "Նշաններ"
        case .flags: "Դրոշներ"
        }
    }

    /// SF Symbol for the bottom bar.
    public var symbolName: String {
        switch self {
        case .frequent: "clock"
        case .smileysPeople: "face.smiling"
        case .animalsNature: "pawprint"
        case .foodDrink: "fork.knife"
        case .activity: "soccerball"
        case .travelPlaces: "car"
        case .objects: "lightbulb"
        case .symbols: "heart"
        case .flags: "flag"
        }
    }
}

public enum SkinTone: Int, CaseIterable, Codable, Sendable { case none, light, mediumLight, medium, mediumDark, dark }

public struct Emoji: Hashable, Sendable {
    public let base: String           // fully-qualified, default tone
    public let version: Double        // emoji version, e.g. 15.1
    public let tones: [String]?       // the five uniform-tone forms, light → dark; nil if none on this iOS

    public init(base: String, version: Double, tones: [String]?) {
        self.base = base; self.version = version; self.tones = tones
    }

    /// The base for `.none`, or when this emoji has no tones on this iOS.
    public func text(in tone: SkinTone) -> String {
        guard tone != .none, let tones, tones.count == 5 else { return base }
        return tones[tone.rawValue - 1]
    }
}

public enum EmojiCatalog {
    private struct Entry {
        let category: EmojiCategory, version: Double, base: String, tonesVersion: Double, tones: [String]?
    }

    /// Parsed once, on first use.
    private static let entries: [Entry] = EmojiData.raw.split(separator: "\n").compactMap { line in
        let f = line.split(separator: "\t", omittingEmptySubsequences: false)
        guard f.count == 5, let c = Int(f[0]).flatMap(EmojiCategory.init(rawValue:)),
              let v = Double(f[1]), let tv = Double(f[3]) else { return nil }
        let tones = f[4].isEmpty ? nil : f[4].split(separator: " ").map(String.init)
        return Entry(category: c, version: v, base: String(f[2]), tonesVersion: tv, tones: tones)
    }

    /// Emoji in `category` that a device supporting emoji up to `maxVersion` can draw, in display order.
    /// Tone forms newer than `maxVersion` are left out. `.frequent` is filled from `EmojiMemory`, so it is empty here.
    public static func emoji(in category: EmojiCategory, maxVersion: Double) -> [Emoji] {
        entries
            .filter { $0.category == category && $0.version <= maxVersion }
            .map { Emoji(base: $0.base, version: $0.version, tones: $0.tonesVersion <= maxVersion ? $0.tones : nil) }
    }

    /// Newest emoji version each iOS release draws (Apple adds emoji in x.4 releases).
    /// iOS 26.4 shipped Emoji 17.0; add a row when Apple ships Emoji 18.0.
    public static func maxEmojiVersion(iOS v: OperatingSystemVersion) -> Double {
        func atLeast(_ major: Int, _ minor: Int) -> Bool {
            v.majorVersion > major || (v.majorVersion == major && v.minorVersion >= minor)
        }
        if atLeast(26, 4) { return 17.0 }
        if atLeast(18, 4) { return 16.0 }
        if atLeast(17, 4) { return 15.1 }
        return 15.0
    }
}
