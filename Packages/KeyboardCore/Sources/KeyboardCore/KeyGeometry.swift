import CoreGraphics

public enum DeviceClass: Sendable { case phone, pad }

public struct KeyboardMetrics: Equatable, Sendable {
    public var rowPitch: CGFloat      // key height + vertical gap
    public var gap: CGFloat           // gap between keys, both axes
    public var topMargin: CGFloat
    public var bottomMargin: CGFloat

    public init(rowPitch: CGFloat, gap: CGFloat, topMargin: CGFloat, bottomMargin: CGFloat) {
        self.rowPitch = rowPitch; self.gap = gap
        self.topMargin = topMargin; self.bottomMargin = bottomMargin
    }

    public func height(rows: Int) -> CGFloat { topMargin + CGFloat(rows) * rowPitch + bottomMargin }

    public static func standard(device: DeviceClass, isLandscape: Bool) -> KeyboardMetrics {
        let pitch: CGFloat = switch (device, isLandscape) {
        // Key heights are 15% below the first device build (46/32/56/68 pt keys); gaps stay 6 pt.
        case (.phone, false): 45
        case (.phone, true): 33
        case (.pad, false): 54
        case (.pad, true): 64
        }
        return KeyboardMetrics(rowPitch: pitch, gap: 6, topMargin: 8, bottomMargin: 2)
    }
}

public struct KeyFrame: Equatable, Sendable {
    public let key: Key
    public let frame: CGRect          // the visible key cap
    public let row: Int
    public init(key: Key, frame: CGRect, row: Int) { self.key = key; self.frame = frame; self.row = row }
}

public enum KeyGeometry {
    public static func frames(for layout: PageLayout, in size: CGSize, metrics: KeyboardMetrics) -> [KeyFrame] {
        guard size.width > 0, layout.columns > 0 else { return [] }
        let unit = size.width / CGFloat(layout.columns)
        var result: [KeyFrame] = []

        func fixedWidth(_ keys: [Key]) -> CGFloat {
            keys.reduce(0) { total, key in
                switch key.width {
                case .unit: total + unit
                case .units(let f): total + unit * CGFloat(f)
                case .flexible: total
                }
            }
        }

        for (rowIndex, row) in layout.rows.enumerated() {
            let y = metrics.topMargin + CGFloat(rowIndex) * metrics.rowPitch
            let leadingW = fixedWidth(row.leading)
            let trailingW = fixedWidth(row.trailing)
            let hasFlexible = row.keys.contains { $0.width == .flexible }
            let fixedCenterW = fixedWidth(row.center)
            let space = max(size.width - leadingW - trailingW, 0)
            let flexibleW = hasFlexible ? max(space - fixedCenterW, 0) : 0

            func slotWidth(_ key: Key) -> CGFloat {
                switch key.width {
                case .unit: unit
                case .units(let f): unit * CGFloat(f)
                case .flexible: flexibleW
                }
            }
            func place(_ keys: [Key], from startX: CGFloat) {
                var x = startX
                for key in keys {
                    let w = slotWidth(key)
                    let slot = CGRect(x: x, y: y, width: w, height: metrics.rowPitch)
                    result.append(KeyFrame(key: key,
                                           frame: slot.insetBy(dx: metrics.gap / 2, dy: metrics.gap / 2),
                                           row: rowIndex))
                    x += w
                }
            }
            let centerW = fixedCenterW + flexibleW
            place(row.leading, from: 0)
            place(row.center, from: leadingW + (space - centerW) / 2)
            place(row.trailing, from: size.width - trailingW)
        }
        return result
    }

    public static func nearest(to point: CGPoint, in frames: [KeyFrame]) -> KeyFrame? {
        var best: KeyFrame?
        var bestDistance = CGFloat.infinity
        for f in frames {
            let dx = max(f.frame.minX - point.x, 0, point.x - f.frame.maxX)
            let dy = max(f.frame.minY - point.y, 0, point.y - f.frame.maxY)
            let d = dx * dx + dy * dy
            if d < bestDistance { best = f; bestDistance = d }
        }
        return best
    }
}
