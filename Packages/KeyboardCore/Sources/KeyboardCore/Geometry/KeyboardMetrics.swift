import CoreGraphics

public enum DeviceClass: Sendable { case phone, pad }

public struct KeyboardMetrics: Equatable, Sendable {
    public var rowPitch: CGFloat  // key height + vertical gap
    public var gap: CGFloat  // gap between keys, both axes
    public var topMargin: CGFloat
    public var bottomMargin: CGFloat

    public init(rowPitch: CGFloat, gap: CGFloat, topMargin: CGFloat, bottomMargin: CGFloat) {
        self.rowPitch = rowPitch
        self.gap = gap
        self.topMargin = topMargin
        self.bottomMargin = bottomMargin
    }

    public func height(rows: Int) -> CGFloat { topMargin + CGFloat(rows) * rowPitch + bottomMargin }

    public static func standard(device: DeviceClass, isLandscape: Bool) -> KeyboardMetrics {
        let pitch: CGFloat =
            switch (device, isLandscape) {
            // Keys are 42/29/52/62 pt: 15% below the first device build, then raised slightly so the digit
            // hints clear the letters. Gaps stay 6 pt.
            case (.phone, false): 48
            case (.phone, true): 35
            case (.pad, false): 58
            case (.pad, true): 68
            }
        // The top margin includes a 32 pt strip above the top row so pop-ups and menus fit above their keys
        // (the extension cannot draw above its own bounds). The strip is where suggestions will go later.
        return KeyboardMetrics(rowPitch: pitch, gap: 6, topMargin: 40, bottomMargin: 2)
    }
}
