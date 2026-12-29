/// What the keys did while somebody tried them all.
public struct KeyLog: Sendable, Equatable {
    /// Nobody presses a key twice this fast. A worn key does it by itself.
    public static let doubledWithin = 0.03
    /// A key still down after this many others were pressed is not held by a finger.
    static let stuckAfter = 5

    public let map: KeyboardMap
    public private(set) var answered: Set<Int> = []
    /// Keys that typed twice for one press.
    public private(set) var doubled: Set<Int> = []
    /// Keys that are down now, with how many others were pressed since.
    public private(set) var down: [Int: Int] = [:]
    private var lastPress: [Int: Double] = [:]

    public init(_ map: KeyboardMap) { self.map = map }

    /// `time` is in seconds, from any start.
    public mutating func press(_ code: Int, at time: Double, isRepeat: Bool = false) {
        guard !isRepeat else { return }
        if let last = lastPress[code], time - last < Self.doubledWithin { doubled.insert(code) }
        lastPress[code] = time
        answered.insert(code)
        for other in down.keys where other != code { down[other]! += 1 }
        down[code] = 0
    }

    public mutating func release(_ code: Int) { down[code] = nil }

    public var stuck: Set<Int> { Set(down.filter { $0.value >= Self.stuckAfter }.keys) }
    public var faulty: Set<Int> { doubled.union(stuck) }
    public var missing: Set<Int> { map.needed.subtracting(answered) }
    public var isComplete: Bool { missing.isEmpty }

    public func hasAnswered(_ key: KeyboardMap.Key) -> Bool { key.codes.contains(where: answered.contains) }

    public var lines: [Line] {
        let needed = map.needed
        return [Line(.keysAnswered, .text("\(needed.count - missing.count)/\(needed.count)")), Line(.faultyKeys, .number(faulty.count))]
    }
}
