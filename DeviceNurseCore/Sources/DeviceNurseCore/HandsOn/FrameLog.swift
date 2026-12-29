/// What came out of the camera: whether there are pictures at all, whether they show anything, and
/// whether they change. A few points of each picture are enough, and no picture is kept.
public struct FrameLog: Sendable, Equatable {
    /// Below this a picture is black; a dark room is still brighter.
    static let black = 6.0
    /// No real picture is exactly the same for so long: a sensor always has some noise.
    static let frozenAfter = 1.5
    static let enoughFrames = 45

    public private(set) var frames = 0
    public private(set) var brightness = 0.0
    public private(set) var hasSeenLight = false
    private var last: [UInt8] = []
    private var lastChange = 0.0
    private var lastTime = 0.0

    public init() {}

    /// `points` are brightness values from fixed places of the picture, `time` is in seconds.
    public mutating func add(_ points: [UInt8], at time: Double) {
        guard !points.isEmpty else { return }
        frames += 1
        brightness = Double(points.reduce(0) { $0 + Int($1) }) / Double(points.count)
        if points != last { lastChange = time }
        last = points
        lastTime = time
        if !isBlack { hasSeenLight = true }
    }

    public var isBlack: Bool { brightness < Self.black }
    public var isFrozen: Bool { frames > 0 && lastTime - lastChange >= Self.frozenAfter }
    public var isFine: Bool { frames >= Self.enoughFrames && hasSeenLight && !isBlack && !isFrozen }
}
