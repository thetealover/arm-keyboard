public enum Page: CaseIterable, Sendable { case letters, numbers, symbols }

public struct Letter: Equatable, Hashable, Sendable {
    public let lower: String, title: String, upper: String
    public init(lower: String, title: String, upper: String) {
        self.lower = lower; self.title = title; self.upper = upper
    }
    public init(_ lower: String) {
        self.init(lower: lower, title: lower.uppercased(), upper: lower.uppercased())
    }
}

public enum KeyAction: Equatable, Hashable, Sendable {
    case letter(Letter)                     // output depends on shift
    case symbol(String)                     // fixed output
    case shift, backspace, space, returnKey, nextKeyboard, dismissKeyboard
    case switchPage(Page)
}

public enum KeyWidth: Equatable, Hashable, Sendable { case unit, units(Double), flexible }

public struct Key: Equatable, Hashable, Identifiable, Sendable {
    public let id: String                   // unique within a page, e.g. "letter.ու", "shift"
    public let action: KeyAction
    public let width: KeyWidth
    public let alternates: [Letter]         // long-press menu; empty for most keys
    public init(id: String, action: KeyAction, width: KeyWidth = .unit, alternates: [Letter] = []) {
        self.id = id; self.action = action; self.width = width; self.alternates = alternates
    }
}

public struct KeyRow: Equatable, Sendable {
    public let leading: [Key], center: [Key], trailing: [Key]
    public var keys: [Key] { leading + center + trailing }
    public init(leading: [Key] = [], center: [Key] = [], trailing: [Key] = []) {
        self.leading = leading; self.center = center; self.trailing = trailing
    }
}

public struct LayoutOptions: Equatable, Sendable {
    public var showsGlobe: Bool, showsDismiss: Bool
    public init(showsGlobe: Bool, showsDismiss: Bool) {
        self.showsGlobe = showsGlobe; self.showsDismiss = showsDismiss
    }
}

public struct PageLayout: Equatable, Sendable {
    public let columns: Int                 // 11 for letters, 10 for numbers and symbols
    public let rows: [KeyRow]
    public init(columns: Int, rows: [KeyRow]) { self.columns = columns; self.rows = rows }
}
