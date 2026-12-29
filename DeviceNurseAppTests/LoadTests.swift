import DeviceNurseCore
import Foundation
import Testing
@testable import DeviceNurse

@MainActor
@Suite(.serialized) struct LoadTests {
    private final class Kept { var answers: [CheckID: [Line]] = [:] }

    private func mark() -> LoadMark { LoadMark(file: .temporaryDirectory.appending(path: UUID().uuidString + "/working-hard")) }
    private func isThere(_ mark: LoadMark) -> Bool { FileManager.default.fileExists(atPath: mark.file.path) }

    @Test func aMacThatWentOffIsAskedAbout() {
        let mark = mark(), kept = Kept(), keep: ([Line], CheckID) -> Void = { kept.answers[$1] = $0 }
        defer { try? FileManager.default.removeItem(at: mark.file.deletingLastPathComponent()) }
        #expect(!LoadTest(mark: mark, startedAt: .now, keep: keep).wasCutShort)

        // The app went away, the Mac did not: nothing to ask, and the mark is gone.
        mark.write()
        #expect(isThere(mark))
        #expect(!LoadTest(mark: mark, startedAt: .now - 3_600, keep: keep).wasCutShort && !isThere(mark))

        // The Mac was started after the mark was made. It asks until it gets an answer.
        mark.write()
        #expect(LoadTest(mark: mark, startedAt: .now + 60, keep: keep).wasCutShort && isThere(mark))
        let test = LoadTest(mark: mark, startedAt: .now + 60, keep: keep)
        test.explain(switchedItselfOff: false)
        #expect(!test.wasCutShort && !isThere(mark) && kept.answers.isEmpty)

        mark.write()
        LoadTest(mark: mark, startedAt: .now + 60, keep: keep).explain(switchedItselfOff: true)
        #expect(!isThere(mark))
        let lines = kept.answers[.loadProcessor] ?? []
        #expect(lines.last == Line(.loadEnding, .text("switchedOff"), source: .person))
        #expect(Board([.load: lines], purpose: .buying).verdict(.load) == .problem)
    }

    /// Started and stopped at once: everything is cleared away, and nothing is called good.
    @Test func stoppingClearsEverythingAway() async throws {
        let mark = mark(), kept = Kept(), test = LoadTest(mark: mark) { kept.answers[$1] = $0 }
        defer { try? FileManager.default.removeItem(at: mark.file.deletingLastPathComponent()) }
        test.start(.long)
        #expect(test.isRunning && test.isBusy)
        test.stop()
        for _ in 0..<500 where test.isRunning { try await Task.sleep(for: .milliseconds(10)) }
        #expect(!test.isRunning && test.ending == .stopped && !isThere(mark))
        #expect(kept.answers[.loadProcessor]?.first?.reading == .unreadable(.stoppedEarly) && kept.answers[.loadGraphics]?.first?.reading == .unreadable(.stoppedEarly))
    }

    /// A copy that is not installed leaves nothing on the Mac.
    @Test func aGuestLeavesNoMark() {
        #expect(!LoadTest(mark: nil, startedAt: .now + 60) { _, _ in }.wasCutShort)
    }

    @Test func thePageSaysWhatTheRunFound() {
        let before = Preferences.shared.language
        defer { Preferences.shared.language = before }
        Preferences.shared.language = .en
        let samples = (1...600).map { LoadSample(seconds: Double($0), processor: $0 > 200 && $0 <= 300 ? 88 : 100, graphics: $0 > 300 ? 10 : nil, vitals: Vitals(celsius: 90)) }
        func headline(_ ending: LoadEnding, _ purpose: Purpose = .buying) -> Headline {
            let kept = Kept(), test = LoadTest(mark: nil) { kept.answers[$1] = $0 }
            test.finish(LoadResult(samples: samples, ending: ending, hasGraphics: true))
            #expect(!test.isRunning && test.ending == ending)
            return Wording.headline(.load, Board(Checkup.merge(Rehearsal.sample("good"), kept.answers), purpose: purpose))
        }
        let good = headline(.finished)
        #expect(good.title == "No mistake under load" && good.advice == "Worked hard for: 10 minutes. At the end the processor still had 88% of its first speed. Still unknown: Writing and reading the drive.")
        #expect(headline(.processorFault).title == "This Mac makes mistakes under load" && headline(.graphicsFault).title == headline(.processorFault).title)
        #expect(!headline(.graphicsFault, .owning).advice.contains("buy"))
        // Without a wrong answer nobody is told that the Mac gives any, nor to leave it.
        let stopped = headline(.graphicsStopped)
        #expect(stopped.title == "The graphics stopped working under load" && stopped.advice.contains("once more") && !stopped.advice.contains("buy"))
        #expect(headline(.tooHot).title == "This Mac gets too hot under load")
        #expect(headline(.stopped).title == "Nobody has put this Mac to work yet")
    }
}
