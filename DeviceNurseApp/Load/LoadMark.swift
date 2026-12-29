import Foundation

/// A small file that is there as long as the Mac works hard. When it is still there after a restart,
/// the Mac did not live to see the end.
struct LoadMark: Sendable {
    let file: URL

    /// On the drive itself before this returns: a Mac that goes off keeps nothing else.
    func write() {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Made anew, so that its date is the start of this run.
        remove()
        let mark = open(file.path, O_WRONLY | O_CREAT, 0o600)
        guard mark >= 0 else { return }
        _ = fcntl(mark, F_FULLFSYNC)
        close(mark)
    }

    func remove() { try? FileManager.default.removeItem(at: file) }

    /// `nil` without a mark; otherwise whether the Mac was started again after it was made. If it was
    /// not, only the app went away.
    func wasCutShort(startedAt boot: Date?) -> Bool? {
        guard let date = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date else { return nil }
        return boot.map { date < $0 } ?? false
    }
}
