/// How hard macOS holds the Mac back to keep it cool, as `ProcessInfo` names it.
public enum HeatLevel: String, Sendable, Codable, CaseIterable, Comparable {
    case nominal, fair, serious, critical

    public static func < (one: HeatLevel, other: HeatLevel) -> Bool { allCases.firstIndex(of: one)! < allCases.firstIndex(of: other)! }
}

/// The Mac at one moment: what decides whether it may go on working hard.
public struct Vitals: Sendable, Equatable {
    public var celsius: Double?
    /// The fastest fan. Not there on a Mac without one.
    public var rpm: Double?
    public var heat: HeatLevel
    /// Not there on a Mac without a battery.
    public var charge: Int?
    public var isPluggedIn: Bool

    public init(celsius: Double? = nil, rpm: Double? = nil, heat: HeatLevel = .nominal, charge: Int? = nil, isPluggedIn: Bool = true) {
        self.celsius = celsius
        self.rpm = rpm
        self.heat = heat
        self.charge = charge
        self.isPluggedIn = isPluggedIn
    }

    /// Below this many percent the battery is kept for its owner.
    public static let lowCharge = 10

    /// Why the Mac must not work hard now; `nil` when it may.
    public var objection: LoadEnding? {
        if heat == .critical { return .tooHot }
        if let charge, charge < Self.lowCharge, !isPluggedIn { return .batteryLow }
        return nil
    }
}

/// About one second of hard work.
public struct LoadSample: Sendable, Equatable {
    /// Since the start. Time the Mac was asleep does not count.
    public var seconds: Double
    /// Work done in a second. The numbers only mean something beside others of the same run.
    public var processor: Double
    /// `nil` as long as the graphics rest.
    public var graphics: Double?
    public var vitals: Vitals

    public init(seconds: Double, processor: Double, graphics: Double? = nil, vitals: Vitals) {
        self.seconds = seconds
        self.processor = processor
        self.graphics = graphics
        self.vitals = vitals
    }
}

/// Why the work ended. The raw values are stored in saved checks.
public enum LoadEnding: String, Sendable, Codable, CaseIterable {
    case finished, stopped, tooHot, batteryLow
    /// An answer that is known in advance came out wrong.
    case processorFault, graphicsFault
    /// macOS gave the work of the graphics back unfinished. That says nothing about their answers.
    case graphicsStopped
    /// The Mac went off in the middle. Nobody but the person in front of it can tell.
    case switchedOff
}
