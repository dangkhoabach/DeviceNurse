import DeviceNurseCore
import DeviceNurseReaders
import Observation

/// The check of this Mac: what has been read so far, and what it means to the person who asks.
@MainActor
@Observable
final class Checkup {
    static let shared = Checkup()

    private(set) var isReading = false
    /// How long the last complete reading took.
    private(set) var duration: Duration?
    private(set) var groups: [CheckGroup: [Line]] = [:]
    /// What somebody found out by hand, under the test it belongs to. Reading again does not undo it.
    private var answers: [CheckID: [Line]] = [:]

    var board: Board {
        Board(Self.merge(groups, answers), purpose: Preferences.shared.purpose)
    }

    static func merge(_ groups: [CheckGroup: [Line]], _ answers: [CheckID: [Line]]) -> [CheckGroup: [Line]] {
        groups.mapValues { $0.flatMap { answers[$0.id] ?? [$0] } }
    }

    func keep(_ lines: [Line], for test: CheckID) { answers[test] = lines }

    /// Reads everything. What was read before stays until its new reading is there.
    func read() {
        guard !isReading else { return }
        isReading = true
        #if DEBUG
        if let sample = Rehearsal.value("sample").map(Rehearsal.sample) {
            groups = sample
            isReading = sample.count < CheckGroup.allCases.count
            duration = .milliseconds(400)
            return
        }
        #endif
        Task {
            let start = ContinuousClock.now
            for await (group, lines) in Scan.run() { groups[group] = lines }
            duration = .now - start
            isReading = false
        }
    }
}
