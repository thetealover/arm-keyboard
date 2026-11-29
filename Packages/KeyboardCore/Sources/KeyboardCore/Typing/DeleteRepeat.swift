import Foundation

public enum DeleteRepeat {
    public static let initialDelay: TimeInterval = 0.4
    /// Gap between repeats: 0.1 s for the first two seconds held, then 0.04 s.
    public static func interval(heldFor: TimeInterval) -> TimeInterval { heldFor < 2.0 ? 0.1 : 0.04 }
}
