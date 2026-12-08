/// Cursor movement while dragging on space. iOS lets a keyboard move the cursor only by a character offset and
/// never shows it the app's text layout, so up and down follow lines ended by Return in the text the host shared
/// when the drag began. A paragraph that wraps on screen is one line here.
///
/// The drag keeps its own copy of that text and of the cursor's place in it, because hosts update the text they
/// share a moment after each move. Kept only for the drag; nothing is stored.
public struct CursorDrag: Sendable {
    private let text: [Character]
    private var position: Int  // may leave 0...text.count: the host can have more text than it shared
    private var goalColumn: Int?  // the column held while moving through shorter lines

    public init(before: String?, after: String?) {
        let before = Array(before ?? "")
        text = before + Array(after ?? "")
        position = before.count
    }

    /// One step sideways (±1); returns the offset for the host.
    public mutating func move(horizontally step: Int) -> Int {
        position += step
        goalColumn = nil
        return step
    }

    /// One line up (-1) or down (+1); returns the offset in UTF-16 units, or 0 when there is no such line.
    public mutating func move(lines step: Int) -> Int {
        guard (0...text.count).contains(position) else { return 0 }
        let start = lineStart(position)
        let column = goalColumn ?? position - start
        let target: Int
        if step < 0 {
            guard start > 0 else { return 0 }
            let above = lineStart(start - 1)
            target = above + min(column, start - 1 - above)
        } else {
            let end = lineEnd(position)
            guard end < text.count else { return 0 }
            target = end + 1 + min(column, lineEnd(end + 1) - (end + 1))
        }
        goalColumn = column
        defer { position = target }
        let span = String(text[min(position, target)..<max(position, target)]).utf16.count
        return target < position ? -span : span
    }

    private func lineStart(_ p: Int) -> Int {
        (text[..<p].lastIndex(of: "\n")).map { $0 + 1 } ?? 0
    }
    private func lineEnd(_ p: Int) -> Int {
        text[p...].firstIndex(of: "\n") ?? text.count
    }
}
