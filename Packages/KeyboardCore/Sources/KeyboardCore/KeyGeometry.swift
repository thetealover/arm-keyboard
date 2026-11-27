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

public struct KeyFrame: Equatable, Sendable {
    public let key: Key
    public let frame: CGRect          // the visible key cap
    public let row: Int
    public init(key: Key, frame: CGRect, row: Int) { self.key = key; self.frame = frame; self.row = row }
}

public enum KeyGeometry {
    /// `maxKeyHeight` caps a key's visible height when rows are spread out (pages with fewer rows than the
    /// letters page); the cap sits at the bottom of its slot, so the bottom row lines up on every page.
    public static func frames(for layout: PageLayout, in size: CGSize, metrics: KeyboardMetrics,
                              maxKeyHeight: CGFloat? = nil) -> [KeyFrame] {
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
            if d < bestDistance { best = f; bestDistance = d }
        }
        return best
    }
}

extension KeyGeometry {
    /// Cells for a long-press menu above `key`, wrapped into as few rows as fit `bounds`, clamped inside it.
    /// Rows are filled evenly with the first (top) row the longest; shorter rows are centred.
    /// Items read left to right, top row first.
    public static func menuCells(count: Int, above key: CGRect, in bounds: CGRect,
                                 minCellWidth: CGFloat = 32) -> [CGRect] {
        guard count > 0, bounds.width > 0 else { return [] }
        let cellWidth = max(key.width, minCellWidth)
        var cellHeight = key.height
        let maxPerRow = max(Int(bounds.width / cellWidth), 1)
        let rows = (count + maxPerRow - 1) / maxPerRow
        let perRow = (count + rows - 1) / rows
        let stripWidth = CGFloat(perRow) * cellWidth

        let x: CGFloat, y: CGFloat
        if rows == 1, let tile = headerTileHeight(preferred: cellHeight, gap: 4, for: key, in: bounds) {
            cellHeight = tile
            x = min(max(key.midX - stripWidth / 2, bounds.minX), bounds.maxX - stripWidth)
            y = bounds.minY
        } else {
            let origin = overlayOrigin(size: CGSize(width: stripWidth, height: CGFloat(rows) * cellHeight),
                                       for: key, in: bounds, aboveGap: 4)
            x = origin.x; y = origin.y
        }

        var cells: [CGRect] = []
        var remaining = count
        for row in 0..<rows {
            let n = min(perRow, remaining)
            remaining -= n
            let rowX = x + (stripWidth - CGFloat(n) * cellWidth) / 2
            for i in 0..<n {
                cells.append(CGRect(x: rowX + CGFloat(i) * cellWidth, y: y + CGFloat(row) * cellHeight,
                                    width: cellWidth, height: cellHeight))
            }
        }
        return cells
    }

    /// Frame for the enlarged key preview: directly above the key when there is room,
    /// otherwise beside it (toward the centre) so the finger on the key does not hide it.
    /// On the top row, under the header strip, it becomes a compact tile pinned to the top edge (see
    /// `headerTileHeight`).
    public static func popupFrame(size: CGSize, for key: CGRect, in bounds: CGRect) -> CGRect {
        if let tile = headerTileHeight(preferred: size.height, gap: 0, for: key, in: bounds) {
            let x = min(max(key.midX - size.width / 2, bounds.minX), bounds.maxX - size.width)
            return CGRect(x: x, y: bounds.minY, width: size.width, height: tile)
        }
        return CGRect(origin: overlayOrigin(size: size, for: key, in: bounds, aboveGap: 0), size: size)
    }

    /// When something above `key` would not fit with a clear gap but there is a header strip of at least 24 pt
    /// (the top row), it is drawn as a tile three quarters of the strip tall, pinned to the top edge, leaving a
    /// visible gap above the key. nil means use the normal placement.
    private static func headerTileHeight(preferred: CGFloat, gap: CGFloat, for key: CGRect,
                                         in bounds: CGRect) -> CGFloat? {
        let room = key.minY - bounds.minY
        guard room >= 24, room < preferred + gap + 12 else { return nil }
        return min(preferred, (room * 0.75).rounded(.down))
    }

    /// Above the key if it fits (overlapping at most the key's upper half, as the system pop-up does). Otherwise up and to the side,
    /// toward the horizontal centre, half a key clear of it, pinned to the top edge, so a thumb on the key
    /// does not hide it. Always clamped inside `bounds`.
    private static func overlayOrigin(size: CGSize, for key: CGRect, in bounds: CGRect,
                                      aboveGap: CGFloat) -> CGPoint {
        let sideGap = key.width / 2
        func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(max(v, lo), max(hi, lo)) }
        let aboveY = key.minY - aboveGap - size.height
        if aboveY >= bounds.minY - key.height * 0.5 {
            return CGPoint(x: clamp(key.midX - size.width / 2, bounds.minX, bounds.maxX - size.width),
                           y: max(aboveY, bounds.minY))
        }
        let x = key.midX > bounds.midX ? key.minX - sideGap - size.width : key.maxX + sideGap
        return CGPoint(x: clamp(x, bounds.minX, bounds.maxX - size.width), y: bounds.minY)
    }
}
