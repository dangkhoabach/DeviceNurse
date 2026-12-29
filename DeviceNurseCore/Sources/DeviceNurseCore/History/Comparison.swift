/// What is different between two checks.
public struct Comparison: Sendable, Equatable {
    public struct Change: Sendable, Equatable, Identifiable {
        public let before, after: Line
        public let verdictBefore, verdictAfter: Verdict?
        public var id: CheckID { after.id }

        public var isWorse: Bool { Self.weight(verdictAfter) > Self.weight(verdictBefore) }
        private static func weight(_ verdict: Verdict?) -> Int { verdict == .problem ? 2 : verdict == .worthALook ? 1 : 0 }
    }

    /// What got worse first, then in the order of the pages.
    public let changes: [Change]
    /// Lines only one of the two checks has a value for: nothing can be said about them.
    public let onlyOnce: [CheckID]
    /// Two different Macs can be compared too, but nothing has changed then.
    public let isSameMac: Bool

    public init(from old: CheckRecord, to new: CheckRecord, purpose: Purpose) {
        let before = old.board(for: purpose), after = new.board(for: purpose)
        var changes: [Change] = [], onlyOnce: [CheckID] = []
        for id in CheckID.allCases where !id.isMomentary {
            let first = before.line(id), second = after.line(id)
            switch (first?.hasValue ?? false, second?.hasValue ?? false) {
            case (true, true):
                guard let first, let second, first.reading != second.reading else { continue }
                changes.append(Change(before: first, after: second, verdictBefore: before.judgement(id)?.verdict, verdictAfter: after.judgement(id)?.verdict))
            case (false, false): continue
            default: onlyOnce.append(id)
            }
        }
        self.changes = changes.filter(\.isWorse) + changes.filter { !$0.isWorse }
        self.onlyOnce = onlyOnce
        isSameMac = [CheckID.serialNumber, .modelIdentifier].allSatisfy { id in
            guard let first = old.masked().reading(id)?.text, let second = new.masked().reading(id)?.text else { return true }
            return first == second
        }
    }
}

extension Line {
    public var hasValue: Bool { if case .value = reading { true } else { false } }
}

extension CheckID {
    /// True for the moment of reading only: that the battery is less full than last week is no change of the Mac.
    public var isMomentary: Bool {
        switch self {
        case .batteryCharge, .batteryTemperature, .charger, .chargerPower, .driveFree, .driveTemperature,
             .wifiSignal, .wifiNoise, .wifiRate, .wifiStandard,
             .temperatureSensors, .hottestSensor, .fanSpeed, .lidAngle, .ambientLight,
             .screenMeasuredRate, .keysAnswered, .trackpadArea, .soundMeasured, .portsAnswered,
             .crashes, .hangs, .incidentReach: true
        // What a run measures depends on the room, the charger and what else was open.
        default: group == .load && isNotedByTest
        }
    }
}
