import DeviceNurseCore
import Foundation
import Observation

/// The tests somebody is walked through, one after the other. The Mac notices what it can; the
/// person has the last word, and what is left out is never called good.
@MainActor
@Observable
final class HandsOn {
    enum Answer { case good, problem, skipped }

    static let shared = HandsOn { Checkup.shared.keep($0, for: $1) }

    private let keep: ([Line], CheckID) -> Void

    private(set) var queue: [CheckID] = []
    private(set) var position = 0
    private(set) var started = Date.now

    /// Whether what the Mac has noticed allows the answer "good".
    private(set) var isReady = false
    /// What the Mac noticed, to be kept with the answer.
    private var notes: [Line] = []
    /// Why this test can't be done here. Kept instead of "skipped".
    private var obstacle: Reading?
    /// What comes after the last test, unless somebody stops before.
    private var next: (() -> Void)?

    var current: CheckID? { queue.indices.contains(position) ? queue[position] : nil }

    init(keep: @escaping ([Line], CheckID) -> Void) { self.keep = keep }

    func start(_ tests: [CheckID], then next: (() -> Void)? = nil) {
        queue = tests
        self.next = next
        move(to: 0)
    }

    func answer(_ answer: Answer) {
        guard let id = current, answer != .good || isReady else { return }
        let reading: Reading = switch answer {
        case .good: .flag(true)
        case .problem: .flag(false)
        case .skipped: obstacle ?? .unreadable(.skipped)
        }
        keep([Line(id, reading, source: .person)] + (answer == .skipped ? [] : notes), id)
        move(to: position + 1)
    }

    /// What the page of a test has found out. A sound or a finger can be late, when another test is
    /// already open: that one must not become good by it.
    func report(_ id: CheckID, isReady: Bool, notes: [Line] = []) {
        guard id == current else { return }
        if self.isReady != isReady { self.isReady = isReady }
        self.notes = notes
    }

    func hinder(_ id: CheckID, _ reading: Reading) {
        if id == current { obstacle = reading }
    }

    /// Ends the walk. The test that was open stays as it was.
    func stop() { queue = [] }

    private func move(to position: Int) {
        self.position = position
        started = .now
        isReady = false
        notes = []
        obstacle = nil
        if position >= queue.count {
            queue = []
            next?()
        }
    }
}
