import DeviceNurseCore
import Foundation
import PDFKit
import Testing
@testable import DeviceNurse

@MainActor
@Suite(.serialized) struct QuickCheckTests {
    /// A walk of its own, on an invented Mac.
    @MainActor private final class Desk {
        var answers: [CheckID: Reading] = [:], isFinished = false
        var groups = Rehearsal.sample("good")
        private(set) var walk: HandsOn!
        private(set) var quick: QuickCheck!

        init() {
            walk = HandsOn { [unowned self] lines, id in answers[id] = lines[0].reading }
            quick = QuickCheck(walk) { [unowned self] in Board(groups, purpose: .buying) } finished: { [unowned self] in isFinished = true }
        }
    }

    @Test func oneStepAfterTheOther() {
        let desk = Desk(), (walk, quick) = (desk.walk!, desk.quick!)
        #expect(!quick.isOpen)
        quick.start()
        #expect(quick.current == .reading && walk.current == nil)
        quick.proceed()
        for id in QuickCheck.tests {
            #expect(quick.current == .test(id) && walk.current == id)
            // Nothing is good before the Mac has noticed what it needs.
            walk.answer(.good)
            #expect(walk.current == id)
            if id == .trackpad { walk.answer(.skipped) } else {
                walk.report(id, isReady: true)
                walk.answer(.good)
            }
        }
        #expect(quick.current == .working && walk.current == nil && !desk.isFinished)
        quick.proceed()
        #expect(quick.current == .done && !quick.isOpen && desk.isFinished && quick.duration != nil)
        #expect(desk.answers.count == QuickCheck.tests.count && desk.answers[.trackpad] == .unreadable(.skipped) && desk.answers[.keys] == .flag(true))
    }

    /// Another page can be opened in the middle; nothing is answered by that, and the same test comes back.
    @Test func itWaitsWhereItWas() {
        let desk = Desk(), (walk, quick) = (desk.walk!, desk.quick!)
        quick.start()
        quick.proceed()
        walk.answer(.problem)
        walk.stop()
        #expect(quick.current == .test(QuickCheck.tests[1]) && quick.isOpen && desk.answers.count == 1)
        // A test that somebody does in between is not a step of it.
        walk.start([.lightChange])
        walk.answer(.skipped)
        #expect(quick.current == .test(QuickCheck.tests[1]))
        quick.resume()
        #expect(walk.current == QuickCheck.tests[1])
        walk.stop()
        quick.skipToSummary()
        #expect(quick.current == .done && desk.answers[QuickCheck.tests[1]] == nil)
    }

    @Test func partsThisMacDoesNotHaveAreLeftOut() {
        let desk = Desk()
        for id in [CheckID.keys, .lidMovement] { desk.groups[id.group] = desk.groups[id.group]!.map { $0.id == id ? Line(id, .notApplicable) : $0 } }
        desk.quick.start()
        desk.quick.proceed()
        #expect(!desk.quick.steps.contains(.test(.keys)) && !desk.quick.steps.contains(.test(.lidMovement)) && desk.quick.steps.count == QuickCheck.tests.count + 1)
    }

    @Test func tenMinutesAreEnough() {
        let seconds = QuickCheck.tests.reduce(QuickCheck.readingSeconds + QuickCheck.workingSeconds) { $0 + Wording.seconds($1) }
        #expect((480...600).contains(seconds))
        #expect(QuickCheck.looks.reduce(0) { $0 + Wording.seconds($1) } < QuickCheck.workingSeconds)
    }

    @Test func theReportSaysWhichCheckItWas() {
        func checked(_ isQuick: Bool, _ language: AppLocale) -> String {
            Wording.report(CheckRecord(date: .now, appVersion: "1.0", purpose: .buying, isQuick: isQuick, lines: Rehearsal.sample("good").values.flatMap(\.self)), in: language).checked
        }
        #expect(checked(true, .en).hasPrefix("Quick Check. Checked on") && checked(true, .vi).hasPrefix("Kiểm nhanh. Đã kiểm"))
        #expect(checked(false, .en).hasPrefix("Checked on"))
    }

    /// The steps for a Mac that can't open the app are of use on paper only.
    @Test(arguments: AppLocale.allCases)
    func theStepsFitOnOnePage(language: AppLocale) throws {
        let before = Preferences.shared.language
        defer { Preferences.shared.language = before }
        Preferences.shared.language = language
        let data = StepsSheet.page(.notSetUp), document = try #require(PDFDocument(data: data))
        #expect(document.pageCount == 1)
        if let folder = ProcessInfo.processInfo.environment["STEPS_FOLDER"] { try data.write(to: URL(filePath: folder).appending(path: "steps-\(language.rawValue).pdf")) }
        #expect(document.string?.contains("devicenurse.sh") == true)
    }
}
