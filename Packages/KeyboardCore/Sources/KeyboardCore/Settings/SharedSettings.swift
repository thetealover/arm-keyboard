import Foundation

/// Settings shared between the app and the keyboard extension through an App Group.
/// With no readable store (`defaults == nil`) every getter returns its default and every write is a no-op.
// `@unchecked`: the only stored property is a `UserDefaults`, which Apple documents as thread-safe but the
// SDK does not mark `Sendable` (checked under Swift 6 on the iOS 27.2 SDK).
public struct SharedSettings: @unchecked Sendable {
    /// The App Group, from the running bundle's `AppGroupIdentifier` Info.plist key (set from
    /// Config/Identifiers.xcconfig). nil where there is none, e.g. in unit tests.
    public static let appGroup: String? = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String

    private enum Key {
        static let haptics = "hapticsEnabled"
        static let sound = "soundEnabled"
        static let onboarding = "onboardingCompleted"
        static let keyboardSeen = "keyboardLastSeen"
        static let fullAccessSeen = "fullAccessLastSeen"
        static let letterLayout = "letterLayout"
        static let autoCapitalization = "autoCapitalizationEnabled"
    }

    private let defaults: UserDefaults?
    /// The backing store for extensions in other files; nil when unreadable.
    var defaultsStore: UserDefaults? { defaults }
    /// False when there is no store at all (e.g. no App Group in the build): callers keep state in memory instead.
    public var isAvailable: Bool { defaults != nil }

    public init(defaults: UserDefaults? = SharedSettings.appGroup.flatMap(UserDefaults.init(suiteName:))) {
        self.defaults = defaults
    }

    private func bool(_ key: String, default value: Bool) -> Bool {
        defaults?.object(forKey: key) as? Bool ?? value
    }

    public var hapticsEnabled: Bool {
        get { bool(Key.haptics, default: true) }
        nonmutating set { defaults?.set(newValue, forKey: Key.haptics) }
    }
    public var soundEnabled: Bool {
        get { bool(Key.sound, default: true) }
        nonmutating set { defaults?.set(newValue, forKey: Key.sound) }
    }
    /// The letters layout picked in the app. Missing or unknown values (e.g. from a later version) read as
    /// `.tenColumns`. The keyboard only reads it, which works with Full Access off.
    public var letterLayout: LetterLayout {
        get { (defaults?.string(forKey: Key.letterLayout)).flatMap(LetterLayout.init(rawValue:)) ?? .tenColumns }
        nonmutating set { defaults?.set(newValue.rawValue, forKey: Key.letterLayout) }
    }
    /// Capital letter at the start of a field and of a sentence. On by default (owner, 2026-12-08).
    public var autoCapitalization: Bool {
        get { bool(Key.autoCapitalization, default: true) }
        nonmutating set { defaults?.set(newValue, forKey: Key.autoCapitalization) }
    }
    public var onboardingCompleted: Bool {
        get { bool(Key.onboarding, default: false) }
        nonmutating set { defaults?.set(newValue, forKey: Key.onboarding) }
    }
    public var keyboardLastSeen: Date? { defaults?.object(forKey: Key.keyboardSeen) as? Date }
    public var fullAccessLastSeen: Date? { defaults?.object(forKey: Key.fullAccessSeen) as? Date }

    public func recordKeyboardSeen(hasFullAccess: Bool, at date: Date) {
        defaults?.set(date, forKey: Key.keyboardSeen)
        if hasFullAccess { defaults?.set(date, forKey: Key.fullAccessSeen) }
    }
}
