public enum Page: CaseIterable, Sendable { case letters, numbers, symbols }

public struct KeyRow: Equatable, Sendable {
    public let leading: [Key], center: [Key], trailing: [Key]
    public var keys: [Key] { leading + center + trailing }
    public init(leading: [Key] = [], center: [Key] = [], trailing: [Key] = []) {
        self.leading = leading
        self.center = center
        self.trailing = trailing
    }
}

public struct LayoutOptions: Equatable, Sendable {
    public var showsGlobe: Bool, showsDismiss: Bool
    public init(showsGlobe: Bool, showsDismiss: Bool) {
        self.showsGlobe = showsGlobe
        self.showsDismiss = showsDismiss
    }
}

public struct PageLayout: Equatable, Sendable {
    public let columns: Int  // 11 on every page, so keys are the same size everywhere
    public let rows: [KeyRow]
    public init(columns: Int, rows: [KeyRow]) {
        self.columns = columns
        self.rows = rows
    }
}
