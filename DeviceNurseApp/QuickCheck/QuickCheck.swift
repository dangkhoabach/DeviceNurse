import DeviceNurseCore
import Foundation
import Observation

/// Ten minutes with a Mac somebody wants to sell: what the Mac says by itself, the tests that find
/// most, and hard work while the case is looked at. It waits where it was when another page is opened.
@MainActor
@Observable
final class QuickCheck {
    enum Step: Hashable { case reading, test(CheckID), working, done }

    static let shared = QuickCheck(HandsOn.shared) { Checkup.shared.board } finished: { Checkup.shared.finishQuickCheck() }

    /// Part by part, so nobody has to jump between them. The other tests are for whoever has more time.
    static let tests: [CheckID] = [
        .screenSpots, .screenEvenness, .keys, .keyboardBacklight, .trackpad, .touchID, .soundMeasurement, .speakers, .headphones, .camera, .ports, .lidMovement,
    ]
    /// Looked at while the Mac works.
    static let looks: [CheckID] = [.bodyCase, .bodyHinge, .bodyScrews, .bodyCoating, .bodyStory]
    /// For the first page and for the hard work.
    static let readingSeconds = 60, workingSeconds = Int(LoadTest.Length.short.rawValue)

    private let walk: HandsOn
    private let board: () -> Board
    private let finished: () -> Void

    private(set) var steps: [Step] = []
    private(set) var position = 0
    private(set) var started = Date.now
    /// How long all of it took.
    private(set) var duration: TimeInterval?

    var current: Step? { steps.indices.contains(position) ? steps[position] : nil }
    /// From its first page to the summary.
    var isOpen: Bool { current != nil && current != .done }

    init(_ walk: HandsOn, board: @escaping () -> Board, finished: @escaping () -> Void) {
        self.walk = walk
        self.board = board
        self.finished = finished
    }

    func start() {
        steps = [.reading] + Self.tests.map(Step.test) + [.working, .done]
        duration = nil
        started = .now
        move(to: 0)
    }

    func proceed() {
        // Only now it is known which parts this Mac has.
        if current == .reading {
            let board = board()
            steps.removeAll { if case .test(let id) = $0 { board.reading(id) == .notApplicable } else { false } }
        }
        move(to: position + 1)
    }

    /// Goes on with the test that was open.
    func resume() { move(to: position) }

    /// What was not reached stays untried.
    func skipToSummary() { move(to: steps.count - 1) }

    func close() { steps = [] }

    private func move(to position: Int) {
        self.position = position
        switch current {
        case .test(let id): walk.start([id]) { [weak self] in self?.proceed() }
        case .done:
            duration = Date.now.timeIntervalSince(started)
            finished()
        case .reading, .working, nil: break
        }
    }

    #if DEBUG
    /// Opens a step to look at: `reading`, `working`, `done`, `paused`, or a test.
    func rehearse(_ step: String) {
        start()
        started = .now - 402
        steps[0] = .reading
        let wanted: Step? = switch step {
        case "reading": .reading
        case "working": .working
        case "done": .done
        case "paused": .test(.trackpad)
        default: CheckID(rawValue: step).map(Step.test)
        }
        move(to: wanted.flatMap(steps.firstIndex) ?? 0)
        if step == "paused" { walk.stop() }
    }
    #endif
}
