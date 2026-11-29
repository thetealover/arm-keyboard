import CoreGraphics

public struct KeyFrame: Equatable, Sendable {
    public let key: Key
    public let frame: CGRect  // the visible key cap
    public let row: Int
    public init(key: Key, frame: CGRect, row: Int) {
        self.key = key
        self.frame = frame
        self.row = row
    }
}

public enum KeyGeometry {
    /// `maxKeyHeight` caps a key's visible height when rows are spread out (pages with fewer rows than the
    /// letters page); the cap sits at the bottom of its slot, so the bottom row lines up on every page.
    public static func frames(
        for layout: PageLayout, in size: CGSize, metrics: KeyboardMetrics,
        maxKeyHeight: CGFloat? = nil
    ) -> [KeyFrame] {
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
                    var cap = slot.insetBy(dx: metrics.gap / 2, dy: metrics.gap / 2)
                    if let maxKeyHeight, cap.height > maxKeyHeight {
                        cap.origin.y = cap.maxY - maxKeyHeight
                        cap.size.height = maxKeyHeight
                    }
                    result.append(KeyFrame(key: key, frame: cap, row: rowIndex))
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
            if d < bestDistance {
                best = f
                bestDistance = d
            }
        }
        return best
    }
}
