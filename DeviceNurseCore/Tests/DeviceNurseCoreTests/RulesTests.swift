import DeviceNurseCore
import Testing

struct RulesTests {
    private func verdict(_ id: CheckID, _ reading: Reading, _ purpose: Purpose = .buying, with others: [Line] = []) -> Verdict? {
        let line = Line(id, reading)
        return Rules(purpose: purpose).judge(line, among: others + [line]).verdict
    }

    /// Each row is one rule: the last value on its good side and the first on its bad side.
    @Test(arguments: [
        (CheckID.batteryCapacity, Reading.number(80), Verdict?.some(.good), Reading.number(79.9), Verdict.worthALook),
        (.batteryCycles, .number(999), .good, .number(1_000), .worthALook),
        (.batteryCondition, .text("good"), .good, .text("service"), .worthALook),
        (.driveSMART, .flag(true), .good, .flag(false), .problem),
        (.driveWear, .number(79), .good, .number(80), .worthALook),
        (.driveWear, .number(99), .worthALook, .number(100), .problem),
        (.driveWarnings, .text("none"), .good, .text("temperature"), .worthALook),
        (.driveWarnings, .text("temperature"), .worthALook, .text("temperature,readOnly"), .problem),
        (.driveMediaErrors, .number(0), .good, .number(1), .problem),
        (.activationLock, .flag(false), .good, .flag(true), .problem),
        (.mdmEnrollment, .flag(false), .good, .flag(true), .problem),
        (.automatedEnrollment, .flag(false), nil, .flag(true), .problem),
        (.blockedAppleServers, .number(0), .good, .number(1), .problem),
        (.managedProfiles, .number(0), .good, .number(1), .problem),
        (.otherProfiles, .number(0), .good, .number(1), .worthALook),
        (.enrollmentTraces, .number(0), nil, .number(1), .worthALook),
        (.findMy, .flag(false), nil, .flag(true), .worthALook),
        (.systemIntegrity, .flag(true), .good, .flag(false), .worthALook),
        (.secureBoot, .flag(true), .good, .flag(false), .worthALook),
        (.signedSystemVolume, .flag(true), .good, .flag(false), .worthALook),
        (.virtualMachine, .flag(false), nil, .flag(true), .worthALook),
        (.wifi, .flag(true), .good, .flag(false), .problem),
        (.bluetooth, .flag(true), .good, .flag(false), .problem),
        (.liquidInPort, .flag(false), .good, .flag(true), .problem),
        (.keys, .flag(true), .good, .flag(false), .problem),
        (.camera, .flag(true), .good, .flag(false), .problem),
        (.faultyKeys, .number(0), .good, .number(1), .worthALook),
        (.loadProcessor, .flag(true), .good, .flag(false), .problem),
        (.loadGraphics, .flag(true), .good, .flag(false), .problem),
        (.loadDrive, .flag(true), .good, .flag(false), .problem),
        (.loadEnding, .text("finished"), nil, .text("tooHot"), .worthALook),
        (.bodyCase, .flag(true), .good, .flag(false), .worthALook),
        (.loadEnding, .text("graphicsFault"), nil, .text("graphicsStopped"), .worthALook),
        (.loadEnding, .text("processorFault"), nil, .text("switchedOff"), .problem),
    ])
    func bothSidesOfEveryLimit(id: CheckID, below: Reading, belowVerdict: Verdict?, above: Reading, aboveVerdict: Verdict) {
        #expect(verdict(id, below) == belowVerdict)
        #expect(verdict(id, above) == aboveVerdict)
    }

    /// The table above has to name every line that can be good or bad.
    @Test func everyJudgedLineHasARule() {
        for id in CheckID.allCases where Rules.isJudged(id) {
            let verdicts = [Reading.flag(true), .flag(false), .number(0), .number(1_000), .text("none"), .text("good"), .text("tooHot")].map { verdict(id, $0) }
            #expect(verdicts.contains { $0 != .untested && $0 != nil }, "\(id.rawValue) has no rule")
        }
    }

    /// What nobody tried, or what was left out, never looks like a part that works.
    @Test(arguments: [ReadFailure.notTried, .skipped, .notAllowed, .notSetUp])
    func whatWasNotTriedIsOpen(reason: ReadFailure) {
        let rules = Rules(purpose: .buying)
        #expect(verdict(.speakers, .unreadable(reason)) == .untested)
        #expect(rules.judge(.sound, in: [Line(.speakers, .flag(true)), Line(.camera, .unreadable(reason))]) == .untested)
        #expect(rules.judge(.sound, in: [Line(.speakers, .flag(false)), Line(.camera, .unreadable(reason))]) == .problem)
    }

    @Test func theOwnersOwnLockIsAProtection() {
        #expect(verdict(.activationLock, .flag(true), .owning) == .good)
        #expect(verdict(.activationLock, .flag(false), .owning) == nil)
        #expect(verdict(.findMy, .flag(true), .owning) == nil)
        #expect(verdict(.mdmEnrollment, .flag(true), .owning) == .worthALook)
        #expect(verdict(.managedProfiles, .number(2), .owning) == .worthALook)
    }

    @Test func aBatteryIsHeldAgainstItsOwnDesign() {
        let design = [Line(.batteryDesignCycles, .number(300))]
        #expect(verdict(.batteryCycles, .number(299), with: design) == .good)
        #expect(verdict(.batteryCycles, .number(300), with: design) == .worthALook)
        let judgement = Rules(purpose: .buying).judge(Line(.batteryCycles, .number(10)), among: design)
        #expect(judgement.limit == 300)
    }

    @Test(arguments: CheckID.allCases)
    func whatCouldNotBeReadIsNeverGood(id: CheckID) {
        #expect(verdict(id, .unreadable(.noPermission)) == .untested)
        #expect(verdict(id, .notApplicable) == .notApplicable)
    }

    @Test func aValueOfTheWrongKindIsNotGood() {
        #expect(verdict(.driveWear, .text("0")) == .untested)
        #expect(verdict(.activationLock, .text("no")) == .untested)
        #expect(verdict(.driveWarnings, .text("somethingNew")) == .untested)
    }

    @Test func aGroupIsAsBadAsItsWorstLine() {
        let rules = Rules(purpose: .buying)
        let good = Line(.batteryCapacity, .number(95)), worn = Line(.batteryCycles, .number(1_200))
        #expect(rules.judge(.battery, in: [good]) == .good)
        #expect(rules.judge(.battery, in: [good, Line(.batteryCondition, .unreadable(.missing))]) == .untested)
        #expect(rules.judge(.battery, in: [good, Line(.batteryCondition, .unreadable(.missing)), worn]) == .worthALook)
        #expect(rules.judge(.locks, in: [Line(.fileVault, .flag(true)), Line(.activationLock, .flag(true))]) == .problem)
    }

    @Test func aGroupCanHaveNothingToJudge() {
        let rules = Rules(purpose: .buying)
        #expect(rules.judge(.battery, in: []) == .untested)
        #expect(rules.judge(.identity, in: [Line(.modelName, .text("iMac"))]) == nil)
        // A line that is only there to be known does not spoil a group when it is missing.
        #expect(rules.judge(.battery, in: [Line(.batteryCapacity, .number(95)), Line(.charger, .unreadable(.missing))]) == .good)
        #expect(rules.judge(.battery, in: [Line(.batteryCapacity, .notApplicable), Line(.charger, .notApplicable)]) == .notApplicable)
    }

    @Test func everyLineBelongsToAGroup() {
        for id in CheckID.allCases { _ = id.group }
        #expect(Set(CheckID.allCases.map(\.group)) == Set(CheckGroup.allCases))
    }
}
