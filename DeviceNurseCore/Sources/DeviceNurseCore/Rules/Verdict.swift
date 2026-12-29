import Foundation

public enum Verdict: String, Sendable, Codable, CaseIterable {
    case good, worthALook, problem, untested, notApplicable
}

/// What one line means.
public struct Judgement: Sendable, Equatable {
    /// `nil` for a line that is there to be known, such as the name of the model.
    public var verdict: Verdict?
    /// The number the reading was held against, if there was one.
    public var limit: Double?

    public init(_ verdict: Verdict?, limit: Double? = nil) {
        self.verdict = verdict
        self.limit = limit
    }
}
