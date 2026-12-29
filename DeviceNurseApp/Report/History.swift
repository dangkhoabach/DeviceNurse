import DeviceNurseCore
import Foundation
import Observation

/// The checks of this Mac that are kept, so that its owner can see what changes over the years.
/// A copy that is not installed keeps none: it is most likely on somebody else's Mac.
@MainActor
@Observable
final class History {
    static let shared: History = {
        #if DEBUG
        if let records = Rehearsal.history { return History(nil, records: records) }
        #endif
        let isGuest = Installation.isPortable || Installation.isTestHost
        return History(isGuest ? nil : CheckStore(folder: .applicationSupportDirectory.appending(path: "DeviceNurse/Checkups")))
    }()

    /// The newest first.
    private(set) var records: [CheckRecord]
    private(set) var isLoaded = false
    private let store: CheckStore?
    /// The check of this run, which grows with every test somebody does.
    private var own: Date?

    var keepsChecks: Bool { store != nil || !records.isEmpty }

    init(_ store: CheckStore?, records: [CheckRecord] = []) {
        self.store = store
        self.records = records
    }

    func load() async {
        guard let store, !isLoaded else { return }
        let found = await Task.detached { store.load() }.value
        // What was kept in the meantime is in both.
        records = (records + found.filter { found in !records.contains { $0.date == found.date } }).sorted { $0.date > $1.date }
        isLoaded = true
    }

    /// Reading again on the same day replaces the check of this run; an app that stays open for a week keeps one for each day.
    func keep(_ record: CheckRecord) {
        guard let store, (try? store.save(record)) != nil else { return }
        if let own, own != record.date, Calendar.current.isDate(own, inSameDayAs: record.date) { remove(own, from: store) }
        own = record.date
        records.removeAll { $0.date == record.date }
        records.insert(record.masked(), at: 0)
    }

    /// Into the Trash, where it can be taken out again.
    func delete(_ record: CheckRecord) {
        guard let store, (try? FileManager.default.trashItem(at: store.file(of: record.date), resultingItemURL: nil)) != nil else { return }
        records.removeAll { $0.date == record.date }
        if own == record.date { own = nil }
    }

    private func remove(_ date: Date, from store: CheckStore) {
        try? FileManager.default.removeItem(at: store.file(of: date))
        records.removeAll { $0.date == date }
    }
}
