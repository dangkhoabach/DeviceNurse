@testable import DeviceNurseLoad
import CryptoKit
import DeviceNurseCore
import Foundation
import Metal
import os
import Testing

/// None of these lets the Mac work hard: one or two threads, for a moment.
struct LoadRunTests {
    /// Work that takes a millisecond of waiting, and ends in `last` after so many pieces.
    private static func idle(_ last: Workload.Outcome = .wrong, after: Int = .max) -> @Sendable () -> Workload.Round {
        {
            var done = 0
            return {
                usleep(1_000)
                done += 1
                return done > after ? last : .done(1)
            }
        }
    }

    private func run(_ seconds: Double, processor: @escaping @Sendable () -> Workload.Round = idle(), graphics: @escaping @Sendable () -> (@Sendable () -> Workload.Round)? = { idle() },
                     vitals: @escaping @Sendable () -> Vitals = { Vitals() }) -> LoadRun {
        LoadRun(seconds: seconds, work: Workload(processorThreads: 2, processor: processor, graphicsThreads: 1, graphics: graphics), interval: 0.05, vitals: vitals)
    }

    private func samples(_ run: LoadRun) async -> [LoadSample] {
        var samples: [LoadSample] = []
        for await sample in run.start() { samples.append(sample) }
        return samples
    }

    @Test func theGraphicsJoinInTheSecondHalf() async {
        let run = run(0.6), samples = await samples(run)
        #expect(run.ending == .finished && run.hasGraphics)
        #expect(samples.last!.seconds >= 0.6 && samples.count >= 4)
        #expect(samples.first!.graphics == nil && samples.last!.graphics! > 0)
        #expect(samples.filter { $0.seconds < 0.3 }.allSatisfy { $0.graphics == nil })
        #expect(samples.allSatisfy { $0.processor > 0 })
    }

    /// One wrong answer ends the run and is a problem of the part that gave it.
    @Test func aWrongAnswerIsAProblem() async {
        let first = run(30, processor: Self.idle(after: 20)), taken = await samples(first)
        let result = LoadResult(samples: taken, ending: first.ending!, hasGraphics: first.hasGraphics)
        #expect((taken.last?.seconds ?? 0) < 10)
        #expect(first.ending == .processorFault)
        let rules = Rules(purpose: .buying), lines = result.processorLines + result.graphicsLines
        #expect(rules.judge(lines.first { $0.id == .loadProcessor }!, among: lines).verdict == .problem)
        #expect(rules.judge(lines.first { $0.id == .loadGraphics }!, among: lines).verdict == .untested)

        let second = run(0.2, graphics: { Self.idle(after: 0) })
        _ = await samples(second)
        #expect(second.ending == .finished || second.ending == .graphicsFault)
        let third = run(1, graphics: { Self.idle(after: 5) })
        _ = await samples(third)
        #expect(third.ending == .graphicsFault)
    }

    /// Graphics that give up have not calculated wrong: worth a look, and to be tried again.
    @Test func graphicsThatStopAreNotCalledWrong() async {
        let run = run(1, graphics: { Self.idle(.stopped, after: 5) })
        let result = LoadResult(samples: await samples(run), ending: run.ending!, hasGraphics: true), lines = result.processorLines + result.graphicsLines
        #expect(run.ending == .graphicsStopped)
        #expect(lines.first { $0.id == .loadGraphics }?.reading == .unreadable(.stoppedEarly))
        #expect(Board([.load: lines], purpose: .buying).verdict(.load) == .worthALook)
    }

    /// Timed by the workers: on a busy machine this test itself waits for its turn before it can look at a clock.
    @Test func stoppingIsQuick() async {
        let stopped = OSAllocatedUnfairLock<ContinuousClock.Instant?>(initialState: nil), worked = OSAllocatedUnfairLock(initialState: ContinuousClock.now)
        let run = run(60, processor: {
            {
                usleep(1_000)
                worked.withLock { $0 = .now }
                return .done(1)
            }
        })
        for await sample in run.start() where sample.seconds > 0.1 && run.ending == nil {
            stopped.withLock { $0 = .now }
            run.stop()
        }
        #expect(run.ending == .stopped)
        #expect(worked.withLock { $0 } - stopped.withLock { $0! } < .milliseconds(200))
    }

    @Test func heatAndAnEmptyBatteryEndIt() async {
        // Not even begun when it is too hot already.
        let hot = run(60, vitals: { Vitals(heat: .critical) })
        #expect(await samples(hot).isEmpty && hot.ending == .tooHot)
        // The battery runs low on the way.
        let charge = OSAllocatedUnfairLock(initialState: 14)
        let empty = run(60, vitals: { Vitals(charge: charge.withLock { $0 -= 1; return $0 }, isPluggedIn: false) })
        #expect(await samples(empty).last?.vitals.charge == 9 && empty.ending == .batteryLow)
    }

    @Test func aMacWithoutGraphicsStillWorks() async {
        let run = run(0.3, graphics: { nil }), samples = await samples(run)
        #expect(run.ending == .finished && !run.hasGraphics && samples.allSatisfy { $0.graphics == nil })
    }

    /// Nobody waits for the samples any more: the work must not go on by itself.
    @Test func leavingEndsIt() async throws {
        let run = run(60)
        let task = Task { for await _ in run.start() {} }
        try await Task.sleep(for: .milliseconds(150))
        task.cancel()
        try await Task.sleep(for: .milliseconds(150))
        #expect(run.ending == .stopped)
    }
}

/// The real work, a few pieces of it: the answers written down have to be the ones this Mac finds.
struct WorkTests {
    @Test func theProcessorGivesTheKnownAnswers() {
        #expect(ProcessorWork.block.withUnsafeBytes { Array(SHA256.hash(data: $0)) } == ProcessorWork.digest)
        let round = ProcessorWork.worker(), clock = ContinuousClock()
        for _ in 0..<5 { guard case .done(1) = round() else { Issue.record("a wrong answer"); return } }
        #expect(clock.measure { _ = round() } < .milliseconds(200))
    }

    /// A Mac that runs the tests can be a virtual one without graphics. One that has them must get its work.
    @Test(.enabled(if: MTLCreateSystemDefaultDevice() != nil)) func theGraphicsGiveTheKnownAnswers() throws {
        let round = try #require(GraphicsWork()).worker()
        for _ in 0..<5 { guard case .done(1...) = round() else { Issue.record("a wrong answer, or none"); return } }
    }
}

struct DriveTestTests {
    private let folder: URL
    init() throws {
        folder = .temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private var files: [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] }

    @Test func whatIsWrittenComesBack() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let steps = OSAllocatedUnfairLock<[Double]>(initialState: [])
        let result = try await DriveTest.run(size: 16 << 20, roomNeeded: 0, in: folder) { step in steps.withLock { $0.append(step) } }
        #expect(result.isIntact && result.bytesWrittenPerSecond! > 0 && result.bytesReadPerSecond! > 0)
        #expect(steps.withLock { $0 == $0.sorted() && $0.last == 1 })
        #expect(files.isEmpty)
        #expect(result.lines.map(\.id) == [.loadDrive, .driveWriteSpeed, .driveReadSpeed])
    }

    /// The file has no name while the test still runs, so nothing is left whatever happens to the app.
    @Test func aCancelledTestLeavesNothing() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let folder = folder, seen = OSAllocatedUnfairLock(initialState: [String]()), work = OSAllocatedUnfairLock<Task<Void, Never>?>(initialState: nil)
        let test = Task {
            _ = await #expect(throws: DriveTest.Obstacle.cancelled) {
                try await DriveTest.run(size: 64 << 20, roomNeeded: 0, in: folder) { _ in
                    seen.withLock { $0 += (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] }
                    work.withLock { $0?.cancel() }
                    usleep(20_000)
                }
            }
        }
        work.withLock { $0 = test }
        await test.value
        #expect(files.isEmpty && seen.withLock { $0.isEmpty })
    }

    @Test func aFullDriveIsLeftAlone() async {
        await #expect(throws: DriveTest.Obstacle.noRoom) { try await DriveTest.run(roomNeeded: .max, in: folder) }
        await #expect(throws: DriveTest.Obstacle.notAllowed) { try await DriveTest.run(roomNeeded: 0, in: folder.appending(path: "none")) }
        try? FileManager.default.removeItem(at: folder)
    }
}
