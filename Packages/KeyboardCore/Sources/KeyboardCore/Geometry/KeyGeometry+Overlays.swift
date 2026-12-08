import CoreGraphics

extension KeyGeometry {
    /// Cells for a long-press menu above `key`, wrapped into as few rows as fit `bounds`, clamped inside it.
    /// Rows are filled evenly with the first (top) row the longest; shorter rows are centred.
    /// Items read left to right, top row first.
    public static func menuCells(
        count: Int, above key: CGRect, in bounds: CGRect,
        minCellWidth: CGFloat = 32
    ) -> [CGRect] {
        guard count > 0, bounds.width > 0 else { return [] }
        let cellWidth = max(key.width, minCellWidth)
        var cellHeight = key.height
        let maxPerRow = max(Int(bounds.width / cellWidth), 1)
        let rows = (count + maxPerRow - 1) / maxPerRow
        let perRow = (count + rows - 1) / rows
        let stripWidth = CGFloat(perRow) * cellWidth

        let x: CGFloat
        let y: CGFloat
        if rows == 1, let tile = headerTileHeight(preferred: cellHeight, gap: 4, for: key, in: bounds) {
            cellHeight = tile
            x = min(max(key.midX - stripWidth / 2, bounds.minX), bounds.maxX - stripWidth)
            y = bounds.minY
        } else {
            let origin = overlayOrigin(
                size: CGSize(width: stripWidth, height: CGFloat(rows) * cellHeight),
                for: key, in: bounds, aboveGap: 4)
            x = origin.x
            y = origin.y
        }

        var cells: [CGRect] = []
        var remaining = count
        for row in 0..<rows {
            let n = min(perRow, remaining)
            remaining -= n
            let rowX = x + (stripWidth - CGFloat(n) * cellWidth) / 2
            for i in 0..<n {
                cells.append(
                    CGRect(
                        x: rowX + CGFloat(i) * cellWidth, y: y + CGFloat(row) * cellHeight,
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
    private static func headerTileHeight(
        preferred: CGFloat, gap: CGFloat, for key: CGRect,
        in bounds: CGRect
    ) -> CGFloat? {
        let room = key.minY - bounds.minY
        guard room >= 24, room < preferred + gap + 12 else { return nil }
        return min(preferred, (room * 0.75).rounded(.down))
    }

    /// Above the key if it fits (overlapping at most the key's upper half, as the system pop-up does). Otherwise up and to the side,
    /// toward the horizontal centre, half a key clear of it, pinned to the top edge, so a thumb on the key
    /// does not hide it. Always clamped inside `bounds`.
    private static func overlayOrigin(
        size: CGSize, for key: CGRect, in bounds: CGRect,
        aboveGap: CGFloat
    ) -> CGPoint {
        let sideGap = key.width / 2
        func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(max(v, lo), max(hi, lo)) }
        let aboveY = key.minY - aboveGap - size.height
        if aboveY >= bounds.minY - key.height * 0.5 {
            return CGPoint(
                x: clamp(key.midX - size.width / 2, bounds.minX, bounds.maxX - size.width),
                y: max(aboveY, bounds.minY))
        }
        let x = key.midX > bounds.midX ? key.minX - sideGap - size.width : key.maxX + sideGap
        return CGPoint(x: clamp(x, bounds.minX, bounds.maxX - size.width), y: bounds.minY)
    }
}

extension KeyGeometry {
    /// The suggestion bar's three slots, left to right: equal widths across the strip above the top row
    /// (`topMargin` less 8 pt, so 32 pt).
    public static func suggestionSlots(width: CGFloat, metrics: KeyboardMetrics) -> [CGRect] {
        let slotWidth = width / 3
        let height = max(metrics.topMargin - 8, 0)
        return (0..<3).map { CGRect(x: CGFloat($0) * slotWidth, y: 0, width: slotWidth, height: height) }
    }
}
