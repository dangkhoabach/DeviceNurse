import Foundation

/// Turns readings into verdicts. Readers never judge, so changing what counts as worn changes one
/// place, and the same reading means the same in the window, in a report and in the script.
public struct Rules: Sendable {
    public var purpose: Purpose

    public init(purpose: Purpose) {
        self.purpose = purpose
    }

    /// `lines` are the other lines of the same check: a cycle count means nothing without the
    /// count the battery was designed for.
    public func judge(_ line: Line, among lines: [Line]) -> Judgement {
        switch line.reading {
        case .notApplicable:
            return Judgement(.notApplicable)
        case .unreadable:
            return Judgement(.untested)
        case .value(let value):
            guard Self.isJudged(line.id) else { return Judgement(nil) }
            return judge(line.id, value, among: lines)
        }
    }

    /// The verdict of a whole group; `nil` when it only holds things to be known. What could not
    /// be read weighs more than what is good: a group with a hole in it does not look clean.
    public func judge(_ group: CheckGroup, in lines: [Line]) -> Verdict? {
        guard lines.contains(where: { $0.id.group == group }) else { return .untested }
        let verdicts = lines.filter { $0.id.group == group }.compactMap { line -> Verdict? in
            if line.reading != .notApplicable, !Self.isJudged(line.id) { return nil }
            return judge(line, among: lines).verdict
        }
        for verdict in [Verdict.problem, .worthALook, .untested, .good] where verdicts.contains(verdict) { return verdict }
        return verdicts.isEmpty ? nil : .notApplicable
    }

    /// Whether a line can be good or bad at all, or is only there to be known.
    public static func isJudged(_ id: CheckID) -> Bool {
        switch id {
        case .activationLock, .mdmEnrollment, .blockedAppleServers, .managedProfiles, .otherProfiles,
             .systemIntegrity, .secureBoot, .signedSystemVolume,
             .batteryCapacity, .batteryCycles, .batteryCondition,
             .driveSMART, .driveWear, .driveWarnings, .driveMediaErrors,
             .wifi, .bluetooth, .liquidInPort, .faultyKeys,
             .panics, .restarts, .loadProcessor, .loadGraphics, .loadDrive:
            true
        default:
            id.isHandsOn || onlyRaisesSuspicion(id)
        }
    }

    /// These can raise a suspicion and never clear one, so they are never called good.
    static func onlyRaisesSuspicion(_ id: CheckID) -> Bool { [.automatedEnrollment, .enrollmentTraces, .findMy, .virtualMachine, .loadEnding].contains(id) }

    private func judge(_ id: CheckID, _ value: Value, among lines: [Line]) -> Judgement {
        switch (id, value) {
        // On the Mac of its owner a lock is a protection; on a Mac being sold it is a reason to
        // stop. The same goes for the management of an employer or a school.
        case (.activationLock, .flag(let on)):
            return purpose == .buying ? Judgement(on ? .problem : .good) : Judgement(on ? .good : nil)
        case (.mdmEnrollment, .flag(let on)):
            return Judgement(on ? (purpose == .buying ? .problem : .worthALook) : .good)
        // This Mac only knows what it was told when it was set up. Apple can have it on record all the same.
        case (.automatedEnrollment, .flag(let on)):
            return Judgement(on ? (purpose == .buying ? .problem : .worthALook) : nil)
        case (.managedProfiles, .number(let count)):
            return Judgement(count > 0 ? (purpose == .buying ? .problem : .worthALook) : .good, limit: 0)
        case (.enrollmentTraces, .number(let count)):
            return Judgement(count > 0 ? .worthALook : nil, limit: 0)
        case (.findMy, .flag(let on)):
            return Judgement(on && purpose == .buying ? .worthALook : nil)
        // Nobody needs these addresses blocked. It hides that a Mac belongs to an organization.
        case (.blockedAppleServers, .number(let count)):
            return Judgement(count > 0 ? .problem : .good, limit: 0)
        case (.otherProfiles, .number(let count)):
            return Judgement(count > 0 ? .worthALook : .good, limit: 0)
        case (.systemIntegrity, .flag(let on)), (.secureBoot, .flag(let on)), (.signedSystemVolume, .flag(let on)):
            return Judgement(on ? .good : .worthALook)
        case (.virtualMachine, .flag(let on)):
            return Judgement(on ? .worthALook : nil)

        case (.batteryCapacity, .number(let percent)):
            let limit = Threshold.batteryCapacityWorthALook.value
            return Judgement(percent < limit ? .worthALook : .good, limit: limit)
        case (.batteryCycles, .number(let cycles)):
            let design = lines.first { $0.id == .batteryDesignCycles }?.reading.number
            let limit = design ?? Threshold.batteryDesignCycles.value
            return Judgement(cycles >= limit ? .worthALook : .good, limit: limit)
        case (.batteryCondition, .text(let condition)):
            return Judgement(condition == BatteryCondition.good.rawValue ? .good : .worthALook)

        case (.driveSMART, .flag(let passed)):
            return Judgement(passed ? .good : .problem)
        case (.driveWear, .number(let percent)):
            if percent >= Threshold.driveWearUsedUp.value { return Judgement(.problem, limit: Threshold.driveWearUsedUp.value) }
            let limit = Threshold.driveWearWorthALook.value
            return Judgement(percent >= limit ? .worthALook : .good, limit: limit)
        case (.driveWarnings, .text(let raw)):
            if raw == DriveWarning.none { return Judgement(.good) }
            let warnings = DriveWarning.list(raw)
            if warnings.isEmpty { return Judgement(.untested) }
            return Judgement(warnings == [.temperature] ? .worthALook : .problem)
        case (.driveMediaErrors, .number(let count)):
            return Judgement(count > 0 ? .problem : .good, limit: 0)

        case (.wifi, .flag(let works)), (.bluetooth, .flag(let works)):
            return Judgement(works ? .good : .problem)
        case (.liquidInPort, .flag(let wet)):
            return Judgement(wet ? .problem : .good)
        case (.faultyKeys, .number(let count)):
            return Judgement(count > 0 ? .worthALook : .good, limit: 0)
        case (.panics, .number(let count)):
            let limit = Threshold.panicsProblem.value
            return Judgement(count >= limit ? .problem : count > 0 ? .worthALook : .good, limit: limit)
        case (.restarts, .number(let count)):
            return Judgement(count > 0 ? .worthALook : .good, limit: 0)
        case (.loadProcessor, .flag(let isRight)), (.loadGraphics, .flag(let isRight)), (.loadDrive, .flag(let isRight)):
            return Judgement(isRight ? .good : .problem)
        // A wrong answer is judged where it was given.
        case (.loadEnding, .text(let ending)):
            return switch LoadEnding(rawValue: ending) {
            case .switchedOff: Judgement(.problem)
            case .tooHot, .graphicsStopped: Judgement(.worthALook)
            default: Judgement(nil)
            }
        // A dent or a missing screw makes a Mac cheaper, not useless.
        case (_, .flag(let isFine)) where id.group == .body:
            return Judgement(isFine ? .good : .worthALook)
        case (_, .flag(let isFine)) where id.isHandsOn:
            return Judgement(isFine ? .good : .problem)

        default:
            // A value of a kind this line never has: say so rather than call it good.
            return Judgement(.untested)
        }
    }
}
