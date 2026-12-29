import DeviceNurseCore
import Testing

struct BoardTests {
    private let groups: [CheckGroup: [Line]] = [
        .locks: [Line(.activationLock, .flag(true)), Line(.mdmEnrollment, .flag(false)), Line(.findMy, .flag(false)), Line(.fileVault, .flag(true))],
        .battery: [Line(.batteryCapacity, .number(78)), Line(.batteryCycles, .number(400)), Line(.batteryDesignCycles, .number(1_000)),
                   Line(.batteryCondition, .unreadable(.missing)), Line(.charger, .unreadable(.missing))],
        .identity: [Line(.modelName, .text("iMac"))],
    ]

    /// Only lines that can be good or bad are counted: a charger without a name is no open question.
    @Test func countsEveryJudgedLineOnce() {
        let board = Board(groups, purpose: .buying)
        #expect(board.marks(.locks) == [.problem, .good])
        #expect(board.marks(.battery) == [.worthALook, .good, .untested])
        #expect(board.marks(.identity).isEmpty)
        #expect([.problem, .worthALook, .good, .untested].map(board.count) == [1, 1, 2, 1])
        #expect(board.verdict(.locks) == .problem)
        #expect(board.judgement(.batteryCycles)?.limit == 1_000)
    }

    @Test func thePurposeChangesTheVerdict() {
        #expect(Board(groups, purpose: .owning).verdict(.locks) == .good)
    }

    /// What was not read yet is shown as such, and not counted as if it had failed.
    @Test func aGroupThatWasNotReadIsOpen() {
        let board = Board(groups, purpose: .buying)
        #expect(board.verdict(.storage) == nil)
        #expect(board.marks(.storage) == [.untested, .untested, .untested, .untested])
        #expect(board.count(.untested) == 1)
    }

    @Test(arguments: CheckID.allCases)
    func everyLineSaysWhereItIsRead(id: CheckID) { #expect(id.origin.map { !$0.isEmpty } ?? id.isHandsOn) }
}
