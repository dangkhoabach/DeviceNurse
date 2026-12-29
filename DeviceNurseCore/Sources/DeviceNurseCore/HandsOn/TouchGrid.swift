/// Which parts of a trackpad have felt a finger.
public struct TouchGrid: Sendable, Equatable {
    public static let columns = 10, rows = 6
    /// The rim is narrower than a finger, so not quite every field has to answer.
    public static let enough = 95.0

    public private(set) var touched: Set<Int> = []

    public init() {}

    /// `x` and `y` run from 0 to 1, from the lower left corner.
    public mutating func touch(_ x: Double, _ y: Double) {
        guard (0...1).contains(x), (0...1).contains(y) else { return }
        touched.insert(min(Int(y * Double(Self.rows)), Self.rows - 1) * Self.columns + min(Int(x * Double(Self.columns)), Self.columns - 1))
    }

    /// A finger that moves fast skips fields: everything between two of its positions was touched too.
    public mutating func touch(from start: (x: Double, y: Double), to end: (x: Double, y: Double)) {
        let steps = max(1, Int((max(abs(end.x - start.x), abs(end.y - start.y)) * 40).rounded(.up)))
        for step in 0...steps {
            let part = Double(step) / Double(steps)
            touch(start.x + (end.x - start.x) * part, start.y + (end.y - start.y) * part)
        }
    }

    public var percent: Double { Double(touched.count) / Double(Self.columns * Self.rows) * 100 }
    public var isComplete: Bool { percent >= Self.enough }
}
