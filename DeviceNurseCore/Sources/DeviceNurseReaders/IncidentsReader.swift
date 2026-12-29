import DeviceNurseCore
import Foundation

/// Reads the reports macOS writes when something goes wrong. Nothing here asks for a permission:
/// what this account may not read is said to be unread, and never to be empty.
public enum IncidentsReader {
    /// About the whole Mac, then about the apps of this account. macOS moves a report into `Retired` after a while.
    private static let system = URL(filePath: "/Library/Logs/DiagnosticReports"), own = URL.libraryDirectory.appending(path: "Logs/DiagnosticReports")

    public static func read() async -> IncidentLog { await offMain { read(system: system, own: own) } }

    static func read(system: URL, own: URL) -> IncidentLog {
        var files: [URL] = [], failure: ReadFailure?
        for folder in [system, own] {
            do {
                files += try list(folder)
                files += (try? list(folder.appending(path: "Retired"))) ?? []
            } catch { if folder == system { failure = ReadFailure(error) } }
        }
        let note = system.appending(path: Incident.panicNote)
        if let name = head(of: note).flatMap({ Incident.panicFile(named: String(decoding: $0, as: UTF8.self)) }), !files.contains(where: { $0.lastPathComponent == name }) { files.append(note) }
        let paths = files
        // One file at a time for each core, so no more than a few are open at once.
        let found = Collected()
        DispatchQueue.concurrentPerform(iterations: paths.count) { index in
            guard let head = head(of: paths[index]), let incident = Incident(head: head, file: paths[index]) else { return }
            found.add(incident)
        }
        return IncidentLog(found.incidents, start: files.compactMap { Incident.date(inName: $0.lastPathComponent) }.min(), failure: failure)
    }

    public static func details(of incident: Incident) async -> IncidentDetails? {
        await offMain { (try? Data(contentsOf: incident.file, options: .mappedIfSafe)).flatMap { IncidentDetails(incident.kind, $0) } }
    }

    private static func list(_ folder: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
            // By far the most of them, and never about an incident.
            .filter { !["core_analytics", ""].contains($0.pathExtension) }
    }

    private static func head(of file: URL) -> Data? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        return try? handle.read(upToCount: Incident.headLength)
    }

    private final class Collected: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var incidents: [Incident] = []
        func add(_ incident: Incident) { lock.withLock { incidents.append(incident) } }
    }
}
