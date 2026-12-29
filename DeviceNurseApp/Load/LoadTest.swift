import DeviceNurseCore
import DeviceNurseLoad
import DeviceNurseReaders
import Foundation
import Observation

/// Puts the Mac to work and keeps what comes out of it. It goes on while other pages are looked at.
@MainActor
@Observable
final class LoadTest {
    enum Length: Double, CaseIterable { case short = 120, long = 600 }
    enum DriveObstacle { case noRoom, notAllowed }

    static let shared = LoadTest(mark: Installation.isPortable || Installation.isTestHost ? nil
        : LoadMark(file: .applicationSupportDirectory.appending(path: "DeviceNurse/working-hard"))) { Checkup.shared.keep($0, for: $1) }

    private let mark: LoadMark?
    private let keep: ([Line], CheckID) -> Void
    private var run: LoadRun?
    private var driveWork: Task<Void, Never>?

    private(set) var isRunning = false
    /// Of the run that is going on, or of the last one.
    private(set) var samples: [LoadSample] = []
    private(set) var length = Length.short
    /// `nil` before the first run and during one.
    private(set) var ending: LoadEnding?
    /// The Mac was started again while it still worked for this app.
    private(set) var wasCutShort = false

    /// From 0 to 1 while the drive is tested.
    private(set) var driveProgress: Double?
    private(set) var driveObstacle: DriveObstacle?

    /// One would spoil what the other measures.
    var isBusy: Bool { isRunning || driveProgress != nil }

    init(mark: LoadMark?, startedAt boot: Date? = bootDate, keep: @escaping ([Line], CheckID) -> Void) {
        self.mark = mark
        self.keep = keep
        wasCutShort = mark?.wasCutShort(startedAt: boot) ?? false
        if !wasCutShort { mark?.remove() }
    }

    func start(_ length: Length) {
        guard !isBusy else { return }
        let run = LoadRun(seconds: length.rawValue)
        self.run = run
        self.length = length
        isRunning = true
        ending = nil
        samples = []
        samples.reserveCapacity(Int(length.rawValue) + 10)
        Task {
            await Task.detached { [mark] in mark?.write() }.value
            // Stopped before it began: then this ends at once.
            for await sample in run.start() { samples.append(sample) }
            finish(LoadResult(samples: samples, ending: run.ending ?? .stopped, hasGraphics: run.hasGraphics))
        }
    }

    func stop() { run?.stop() }

    func finish(_ result: LoadResult) {
        mark?.remove()
        run = nil
        isRunning = false
        ending = result.ending
        keep(result.processorLines, .loadProcessor)
        keep(result.graphicsLines, .loadGraphics)
    }

    func explain(switchedItselfOff: Bool) {
        mark?.remove()
        wasCutShort = false
        guard switchedItselfOff else { return }
        keep([Line(.loadProcessor, .unreadable(.stoppedEarly)), Line(.loadEnding, .text(LoadEnding.switchedOff.rawValue), source: .person)], .loadProcessor)
    }

    func testDrive() {
        guard !isBusy else { return }
        driveProgress = 0
        driveObstacle = nil
        driveWork = Task {
            do throws(DriveTest.Obstacle) {
                let result = try await DriveTest.run { step in Task { @MainActor in if self.driveProgress != nil { self.driveProgress = step } } }
                keep(result.lines, .loadDrive)
            } catch {
                driveObstacle = switch error {
                case .noRoom: .noRoom
                case .notAllowed: .notAllowed
                case .cancelled: nil
                }
            }
            driveProgress = nil
        }
    }

    func stopDrive() { driveWork?.cancel() }

    /// The work ends with the app, and nothing about it is left to ask.
    func quit() {
        guard isRunning else { return }
        stop()
        mark?.remove()
    }

    #if DEBUG
    func rehearse(_ samples: [LoadSample], _ ending: LoadEnding?, asks: Bool, drive: Double?) {
        wasCutShort = asks
        driveProgress = drive
        guard !asks, drive == nil else { return }
        length = .long
        self.samples = samples
        isRunning = ending == nil
        if let ending { finish(LoadResult(samples: samples, ending: ending, hasGraphics: true)) }
    }
    #endif
}
