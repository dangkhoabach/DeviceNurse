import Foundation

/// The parts of a Mac that are checked, in the order they are shown: a lock is the one thing that
/// can make a Mac worthless to the person buying it.
public enum CheckGroup: String, Sendable, Codable, CaseIterable {
    case locks, identity, battery, storage, screen, keyboard, sound, connections, sensors, body, incidents, load
}

/// Who a check is for. The same reading can mean two things: Activation Lock protects the Mac of
/// its owner, and makes the Mac useless to somebody who buys it.
public enum Purpose: String, Sendable, Codable, CaseIterable {
    case buying, owning
}

/// Where a line comes from.
public enum Source: String, Sendable, Codable {
    /// Read from the Mac.
    case machine
    /// Seen, heard or felt by the person who does the check.
    case person
    /// Worked out from other readings.
    case derived
}

public enum Value: Sendable, Codable, Equatable {
    case text(String)
    case number(Double)
    case flag(Bool)
}

/// Why a value could not be read. A line that could not be read never counts as good.
public enum ReadFailure: String, Sendable, Codable, CaseIterable {
    /// macOS does not have the value, or no longer under the name it is known by.
    case missing
    /// This account may not read it.
    case noPermission
    /// The tool was there but took too long.
    case timedOut
    /// There was an answer, and it is none of the answers known.
    case notUnderstood
    /// Something else on the Mac was reading at the same moment.
    case busy
    /// What would have to be read is switched off.
    case switchedOff
    /// It takes a person, and nobody has tried it yet.
    case notTried
    /// The person who does the check left it out.
    case skipped
    /// macOS keeps the app from the camera or the microphone.
    case notAllowed
    /// It has to be set up in System Settings first: a sensor without a fingerprint to compare with.
    case notSetUp
    /// The Mac was put to work, and that ended before it could say anything.
    case stoppedEarly
}

public enum Reading: Sendable, Codable, Equatable {
    case value(Value)
    /// This Mac has no such part: a battery in a Mac mini.
    case notApplicable
    case unreadable(ReadFailure)

    public static func text(_ text: String) -> Reading { .value(.text(text)) }
    public static func flag(_ flag: Bool) -> Reading { .value(.flag(flag)) }
    public static func number(_ number: Double) -> Reading { .value(.number(number)) }
    public static func number(_ number: Int) -> Reading { .value(.number(Double(number))) }

    /// The value, or `.unreadable(.missing)` without one.
    public init(_ text: String?) { self = text.map(Reading.text) ?? .unreadable(.missing) }
    public init(_ flag: Bool?) { self = flag.map(Reading.flag) ?? .unreadable(.missing) }
    public init(_ number: Double?) { self = number.map { .number($0) } ?? .unreadable(.missing) }
    public init(_ number: Int?) { self = number.map { .number($0) } ?? .unreadable(.missing) }

    public var text: String? { if case .value(.text(let text)) = self { text } else { nil } }
    public var number: Double? { if case .value(.number(let number)) = self { number } else { nil } }
    public var flag: Bool? { if case .value(.flag(let flag)) = self { flag } else { nil } }
}

/// One line of a check: what was looked at and what was found. What it means is not in here; see `Rules`.
public struct Line: Sendable, Codable, Equatable, Identifiable {
    public var id: CheckID
    public var reading: Reading
    public var source: Source

    public init(_ id: CheckID, _ reading: Reading, source: Source = .machine) {
        self.id = id
        self.reading = reading
        self.source = source
    }
}
