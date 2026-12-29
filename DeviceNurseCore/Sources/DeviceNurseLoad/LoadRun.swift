import DeviceNurseCore
import DeviceNurseReaders
import Foundation
import os

/// What the Mac is given to do.
public struct Workload: Sendable {
    public enum Outcome: Sendable {
        /// The answer was right, and this is how much work it took.
        case done(Int)
        case wrong
        /// There was no answer.
        case stopped
    }

    /// Does a piece of work that takes well under 50 ms.
    public typealias Round = () -> Outcome

    var processorThreads: Int
    var processor: @Sendable () -> Round
    var graphicsThreads: Int
    /// `nil` when there are no graphics to give work to.
    var graphics: @Sendable () -> (@Sendable () -> Round)?

    /// Every core, and the graphics.
    public static let everything = Workload(
        processorThreads: ProcessInfo.processInfo.activeProcessorCount, processor: { ProcessorWork.worker() },
        graphicsThreads: GraphicsWork.workers, graphics: {
            guard let work = GraphicsWork() else { return nil }
            return { work.worker() }
        })
}

/// Lets the Mac work as hard as it can for a while, checks every answer, and watches heat, fans and battery.
public final class LoadRun: Sendable {
    private struct State {
        var ending: LoadEnding?
        var processor = 0, graphics = 0
        var hasGraphics = true
    }

    private let seconds, interval: Double
    private let work: Workload
    private let vitals: (@Sendable () -> Vitals)?
    private let state = OSAllocatedUnfairLock(initialState: State())
    private let wake = DispatchSemaphore(value: 0)
    private let workers = DispatchGroup()

    public convenience init(seconds: Double) { self.init(seconds: seconds, work: .everything) }

    /// `vitals` and `interval` are for tests.
    init(seconds: Double, work: Workload, interval: Double = 1, vitals: (@Sendable () -> Vitals)? = nil) {
        self.seconds = seconds
        self.work = work
        self.interval = interval
        self.vitals = vitals
    }

    /// `nil` as long as it works.
    public var ending: LoadEnding? { state.withLock(\.ending) }
    /// `false` once it turned out that there are none to give work to.
    public var hasGraphics: Bool { state.withLock(\.hasGraphics) }

    /// Every worker looks for this after each piece of work.
    public func stop() { end(.stopped) }

    /// The first reason to end is the one that counts.
    private func end(_ reason: LoadEnding) {
        state.withLock { if $0.ending == nil { $0.ending = reason } }
        wake.signal()
    }

    /// Starts, and hands over a sample every second. The stream ends when the last worker has stopped.
    public func start() -> AsyncStream<LoadSample> {
        AsyncStream { stream in
            stream.onTermination = { [weak self] in if case .cancelled = $0 { self?.stop() } }
            // As urgent as the window, so that the samples come in time. It hardly does anything.
            launch(.userInteractive) { [self] in
                watch(stream)
                workers.wait()
                stream.finish()
            }
        }
    }

    private func watch(_ stream: AsyncStream<LoadSample>.Continuation) {
        let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: "Load test")
        defer { ProcessInfo.processInfo.endActivity(activity) }
        let monitor = VitalsMonitor()
        let read: () -> Vitals = vitals ?? monitor.read
        if let objection = read().objection { return end(objection) }

        let graphics = work.graphics()
        state.withLock { $0.hasGraphics = graphics != nil }
        // Stands still while the Mac sleeps.
        let clock = SuspendingClock(), start = clock.now
        var last = (seconds: 0.0, processor: 0, graphics: 0), graphicsRun = false
        employ(work.processorThreads, \.processor, wrong: .processorFault, work.processor)
        while true {
            let next = (last.seconds / interval).rounded(.down) * interval + interval
            if wake.wait(timeout: .now() + max(0, next - (clock.now - start) / .seconds(1))) == .success { return }
            let now = (clock.now - start) / .seconds(1), done = state.withLock { ($0.processor, $0.graphics) }, vitals = read()
            let time = now - last.seconds
            stream.yield(LoadSample(seconds: now, processor: Double(done.0 - last.processor) / time, graphics: graphicsRun ? Double(done.1 - last.graphics) / time : nil, vitals: vitals))
            last = (now, done.0, done.1)
            if let objection = vitals.objection { return end(objection) }
            if now >= seconds { return end(.finished) }
            if let graphics, !graphicsRun, now >= seconds / 2 {
                employ(work.graphicsThreads, \.graphics, wrong: .graphicsFault, graphics)
                graphicsRun = true
            }
        }
    }

    private func employ(_ count: Int, _ counter: WritableKeyPath<State, Int> & Sendable, wrong: LoadEnding, _ make: @escaping @Sendable () -> Workload.Round) {
        for _ in 0..<count {
            workers.enter()
            // One step below the window, which has to stay smooth, and above what would only get the slow cores.
            launch(.userInitiated) { [self] in
                defer { workers.leave() }
                let round = make()
                while ending == nil {
                    switch round() {
                    case .done(let amount): state.withLock { $0[keyPath: counter] += amount }
                    case .wrong: return end(wrong)
                    // Only the graphics can: the processor always comes back with an answer.
                    case .stopped: return end(.graphicsStopped)
                    }
                }
            }
        }
    }

    private func launch(_ quality: QualityOfService, _ body: @escaping @Sendable () -> Void) {
        let thread = Thread(block: body)
        thread.qualityOfService = quality
        thread.start()
    }
}
