import Foundation

/// A whole check with every line judged: what the window, a report and a comparison all start from.
public struct Board: Sendable, Equatable {
    public let purpose: Purpose
    /// Groups that were not read yet are not in here.
    public let groups: [CheckGroup: [Line]]
    private let judgements: [CheckID: Judgement]

    public init(_ groups: [CheckGroup: [Line]], purpose: Purpose) {
        self.purpose = purpose
        self.groups = groups
        let rules = Rules(purpose: purpose), all = groups.values.flatMap(\.self)
        judgements = Dictionary(all.map { ($0.id, rules.judge($0, among: all)) }, uniquingKeysWith: { first, _ in first })
    }

    public func line(_ id: CheckID) -> Line? { groups[id.group]?.first { $0.id == id } }
    public func reading(_ id: CheckID) -> Reading? { line(id)?.reading }
    public func judgement(_ id: CheckID) -> Judgement? { judgements[id] }

    /// `nil` for a group that was not read yet, or that only holds things to be known.
    public func verdict(_ group: CheckGroup) -> Verdict? {
        groups[group].flatMap { Rules(purpose: purpose).judge(group, in: $0) }
    }

    /// One verdict for each line that got one, in the order of the lines.
    public func marks(_ group: CheckGroup) -> [Verdict] {
        guard let lines = groups[group] else {
            return CheckID.allCases.filter { $0.group == group && Rules.isJudged($0) && !Rules.onlyRaisesSuspicion($0) && !$0.isNotedByTest }.map { _ in .untested }
        }
        return lines.filter { Rules.isJudged($0.id) }.compactMap { judgements[$0.id]?.verdict }.filter { $0 != .notApplicable }
    }

    /// The tests that wait for a person, in the order of the pages.
    public var toTry: [CheckID] {
        CheckGroup.allCases.flatMap { groups[$0] ?? [] }.filter { $0.id.isHandsOn && $0.reading == .unreadable(.notTried) }.map(\.id)
    }

    public func count(_ verdict: Verdict) -> Int {
        CheckGroup.allCases.filter { groups[$0] != nil }.reduce(0) { $0 + marks($1).count { $0 == verdict } }
    }
}
